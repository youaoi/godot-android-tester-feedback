package io.github.youaoi.androidtesterfeedback;

import android.Manifest;
import android.app.Activity;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Build;
import android.util.Log;
import android.widget.Toast;

import androidx.annotation.NonNull;
import androidx.annotation.RequiresApi;
import androidx.core.app.ActivityCompat;
import androidx.core.app.NotificationManagerCompat;
import androidx.core.content.ContextCompat;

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
}
