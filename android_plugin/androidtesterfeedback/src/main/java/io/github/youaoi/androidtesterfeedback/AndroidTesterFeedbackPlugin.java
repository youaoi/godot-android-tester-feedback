package io.github.youaoi.androidtesterfeedback;

import android.Manifest;
import android.app.Activity;
import android.app.Application;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.util.Log;
import android.view.View;
import android.view.WindowManager;
import android.widget.Toast;

import androidx.annotation.NonNull;
import androidx.annotation.Nullable;
import androidx.annotation.RequiresApi;
import androidx.core.app.ActivityCompat;
import androidx.core.app.NotificationManagerCompat;
import androidx.core.content.ContextCompat;
import androidx.core.graphics.Insets;
import androidx.core.view.ViewCompat;
import androidx.core.view.WindowCompat;
import androidx.core.view.WindowInsetsCompat;
import androidx.core.view.WindowInsetsControllerCompat;

import com.google.firebase.appdistribution.FirebaseAppDistribution;
import com.google.firebase.appdistribution.InterruptionLevel;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.io.File;
import java.util.Arrays;
import java.util.HashSet;
import java.util.Set;

/** Reports screenshots to Godot and opens Firebase App Distribution's feedback form. */
public class AndroidTesterFeedbackPlugin extends GodotPlugin {
    private static final String TAG = "AndroidTesterFeedback";
    private static final SignalInfo SCREENSHOT_DETECTED = new SignalInfo("screenshot_detected");
    private static final SignalInfo NOTIFICATION_RESULT = new SignalInfo("notification_result", String.class);
    private static final SignalInfo FEEDBACK_FAILED = new SignalInfo("feedback_failed");
    private static final int REQUEST_NOTIFICATIONS = 7302;

    // These fields are only used on the UI thread.
    private boolean wanted = false;
    private boolean resumed = true;
    private CaptureDetector detector;
    private String notificationNotice = "";

    public AndroidTesterFeedbackPlugin(Godot godot) {
        super(godot);
    }

    /** Must differ from the GDScript class name: on Android the singleton would hide that class. */
    @NonNull
    @Override
    public String getPluginName() {
        return "AndroidTesterFeedbackLibrary";
    }

    @NonNull
    @Override
    public Set<SignalInfo> getPluginSignals() {
        return new HashSet<>(Arrays.asList(SCREENSHOT_DETECTED, NOTIFICATION_RESULT, FEEDBACK_FAILED));
    }

    /** "ready" or "firebase_not_configured". */
    @UsedByGodot
    public String get_status() {
        try {
            FirebaseAppDistribution.getInstance();
            return "ready";
        } catch (Throwable t) {
            Log.w(TAG, "Firebase App Distribution is not available: " + t.getClass().getSimpleName());
            return "firebase_not_configured";
        }
    }

    @UsedByGodot
    public boolean can_detect_capture() {
        return Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE;
    }

    @UsedByGodot
    public void start_capture_detection() {
        runOnHostThread(() -> {
            wanted = true;
            updateDetector();
        });
    }

    @UsedByGodot
    public void stop_capture_detection() {
        runOnHostThread(() -> {
            wanted = false;
            updateDetector();
        });
    }

    /** Opens the form with the image at an absolute path inside the app's own storage. */
    @UsedByGodot
    public void start_feedback(String imagePath, String notice) {
        runOnHostThread(() -> {
            try {
                FirebaseAppDistribution.getInstance().startFeedback(notice, Uri.fromFile(new File(imagePath)));
            } catch (Throwable t) {
                Log.e(TAG, "Could not start feedback", t);
                emitSignal(FEEDBACK_FAILED.getName());
            }
        });
    }

    /** Asks for the notification permission when needed, then shows Firebase's feedback notification. */
    @UsedByGodot
    public void show_notification(String notice) {
        runOnHostThread(() -> {
            Activity activity = getActivity();
            if (activity == null) {
                emitSignal(NOTIFICATION_RESULT.getName(), "failed");
                return;
            }
            notificationNotice = notice;
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU
                    && ContextCompat.checkSelfPermission(activity, Manifest.permission.POST_NOTIFICATIONS)
                            != PackageManager.PERMISSION_GRANTED) {
                ActivityCompat.requestPermissions(
                        activity, new String[] {Manifest.permission.POST_NOTIFICATIONS}, REQUEST_NOTIFICATIONS);
                return; // Continues in onMainRequestPermissionsResult.
            }
            postNotification(activity);
        });
    }

    @UsedByGodot
    public void show_toast(String text) {
        runOnHostThread(() -> {
            Activity activity = getActivity();
            if (activity != null) {
                Toast.makeText(activity, text, Toast.LENGTH_LONG).show();
            }
        });
    }

    @Override
    public void onMainRequestPermissionsResult(int requestCode, String[] permissions, int[] grantResults) {
        if (requestCode != REQUEST_NOTIFICATIONS) {
            return;
        }
        Activity activity = getActivity();
        if (activity != null && grantResults.length > 0 && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
            postNotification(activity);
        } else {
            emitSignal(NOTIFICATION_RESULT.getName(), "permission_denied");
        }
    }

    private void postNotification(Activity activity) {
        String result = "shown";
        if (!NotificationManagerCompat.from(activity).areNotificationsEnabled()) {
            result = "permission_denied";
        } else {
            try {
                FirebaseAppDistribution.getInstance()
                        .showFeedbackNotification(notificationNotice, InterruptionLevel.LOW);
            } catch (Throwable t) {
                Log.e(TAG, "Could not show the feedback notification", t);
                result = "failed";
            }
        }
        emitSignal(NOTIFICATION_RESULT.getName(), result);
    }

    @Nullable
    @Override
    public View onMainCreate(Activity activity) {
        if (activity != null
                && Build.VERSION.SDK_INT >= Build.VERSION_CODES.VANILLA_ICE_CREAM
                && activity.getApplicationInfo().targetSdkVersion >= Build.VERSION_CODES.VANILLA_ICE_CREAM) {
            FormInsets.register(activity.getApplication());
        }
        return super.onMainCreate(activity);
    }

    @Override
    public void onMainResume() {
        resumed = true;
        updateDetector();
    }

    @Override
    public void onMainPause() {
        resumed = false;
        updateDetector();
    }

    @Override
    public void onMainDestroy() {
        wanted = false;
        updateDetector();
    }

    private void updateDetector() {
        if (!can_detect_capture()) {
            return;
        }
        boolean active = wanted && resumed;
        Activity activity = getActivity();
        if (active && detector == null && activity != null) {
            detector = new CaptureDetector(activity, () -> emitSignal(SCREENSHOT_DETECTED.getName()));
        } else if (!active && detector != null) {
            detector.stop();
            detector = null;
        }
    }

    /** Kept in its own class so that older Android versions never load the API 34 types. */
    @RequiresApi(Build.VERSION_CODES.UPSIDE_DOWN_CAKE)
    private static final class CaptureDetector {
        private final Activity activity;
        private final Activity.ScreenCaptureCallback callback;

        CaptureDetector(Activity activity, Runnable onCapture) {
            this.activity = activity;
            this.callback = onCapture::run;
            activity.registerScreenCaptureCallback(activity.getMainExecutor(), callback);
        }

        void stop() {
            activity.unregisterScreenCaptureCallback(callback);
        }
    }

    /**
     * Keeps Firebase's form clear of the system bars, the cutout and the keyboard. Android 15 or later draws
     * apps that target it edge to edge, but the SDK (16.0.0-beta21) does not handle that: its send button lies
     * under the status bar and cannot be pressed. Without that activity in the app, this does nothing.
     */
    @RequiresApi(Build.VERSION_CODES.VANILLA_ICE_CREAM)
    private static final class FormInsets implements Application.ActivityLifecycleCallbacks {
        private static final String FORM = "com.google.firebase.appdistribution.impl.FeedbackActivity";
        private static boolean registered = false;

        /** Once per process. It stays, because the form can be recreated after Godot's activity is gone. */
        static void register(Application application) {
            if (!registered) {
                registered = true;
                application.registerActivityLifecycleCallbacks(new FormInsets());
            }
        }

        /** Runs after onCreate, when AppCompat has put its own content view in place. */
        @Override
        public void onActivityPostCreated(@NonNull Activity activity, @Nullable Bundle state) {
            View content = activity.findViewById(android.R.id.content);
            if (!FORM.equals(activity.getClass().getName()) || content == null) {
                return;
            }
            activity.getWindow().setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE);
            // The form is always light, so the clock and the icons have to be dark.
            WindowInsetsControllerCompat bars =
                    WindowCompat.getInsetsController(activity.getWindow(), activity.getWindow().getDecorView());
            bars.setAppearanceLightStatusBars(true);
            bars.setAppearanceLightNavigationBars(true);
            ViewCompat.setOnApplyWindowInsetsListener(content, (view, insets) -> {
                Insets space = insets.getInsets(WindowInsetsCompat.Type.systemBars()
                        | WindowInsetsCompat.Type.displayCutout() | WindowInsetsCompat.Type.ime());
                view.setPadding(space.left, space.top, space.right, space.bottom);
                return WindowInsetsCompat.CONSUMED; // No second padding when a later SDK handles them itself.
            });
            ViewCompat.requestApplyInsets(content);
        }

        @Override
        public void onActivityCreated(@NonNull Activity activity, @Nullable Bundle state) {}

        @Override
        public void onActivityStarted(@NonNull Activity activity) {}

        @Override
        public void onActivityResumed(@NonNull Activity activity) {}

        @Override
        public void onActivityPaused(@NonNull Activity activity) {}

        @Override
        public void onActivityStopped(@NonNull Activity activity) {}

        @Override
        public void onActivitySaveInstanceState(@NonNull Activity activity, @NonNull Bundle state) {}

        @Override
        public void onActivityDestroyed(@NonNull Activity activity) {}
    }
}
