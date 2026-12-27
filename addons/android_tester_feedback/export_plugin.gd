@tool
extends EditorExportPlugin
## Adds the Android library and the Firebase SDK to tester builds only.
##
## Nothing is added unless the export preset turns it on, or the environment variable
## ANDROID_TESTER_FEEDBACK is "1". The variable wins over the preset (any other value, even an empty one, turns it off).
## The full App Distribution SDK contains self-update code, so never ship it to Google Play.

const OPTION_ENABLED := "android_tester_feedback/enabled"
const OPTION_CONFIG := "android_tester_feedback/google_services_json"
const ENV_ENABLED := "ANDROID_TESTER_FEEDBACK"
const ENV_CONFIG := "ANDROID_TESTER_FEEDBACK_GOOGLE_SERVICES_JSON"
const AAR := "res://addons/android_tester_feedback/bin/AndroidTesterFeedback.%s.aar"
const PLUGIN_CLASS := "io.github.youaoi.androidtesterfeedback.AndroidTesterFeedbackPlugin"
## Keep in step with the -api version in the Android library's build.gradle.
const FIREBASE_SDK := "com.google.firebase:firebase-appdistribution:16.0.0-beta21"
## The SDK asks for these only for its self-update feature. The value is the export option that a game
## uses to ask for the same permission itself, or "" when Godot only offers the custom permissions.
const SDK_PERMISSIONS := {
	"android.permission.REQUEST_INSTALL_PACKAGES": "",
	"android.permission.READ_EXTERNAL_STORAGE": "permissions/read_external_storage",
	"android.permission.WRITE_EXTERNAL_STORAGE": "permissions/write_external_storage",
}
const VALUES_FILE := "res://android/build/res/values/android_tester_feedback.xml"


func _get_name() -> String:
	return "AndroidTesterFeedback"


func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform is EditorExportPlatformAndroid


func _get_export_options(_platform: EditorExportPlatform) -> Array[Dictionary]:
	return [
		{"option": {"name": OPTION_ENABLED, "type": TYPE_BOOL}, "default_value": false},
		{
			"option": {
				"name": OPTION_CONFIG,
				"type": TYPE_STRING,
				"hint": PROPERTY_HINT_GLOBAL_FILE,
				"hint_string": "*.json",
			},
			"default_value": "",
		},
	]


func _is_enabled() -> bool:
	return resolve_enabled(OS.has_environment(ENV_ENABLED), OS.get_environment(ENV_ENABLED), get_option(OPTION_ENABLED) == true)


static func resolve_enabled(has_env: bool, env: String, preset: bool) -> bool:
	return env == "1" if has_env else preset


func _export_begin(features: PackedStringArray, is_debug: bool, _path: String, _flags: int) -> void:
	if not features.has("android"):
		return
	# Always remove the values of an interrupted tester build first, so they cannot reach a store build.
	_remove_values()
	if not _is_enabled():
		return
	var aar := AAR % ("debug" if is_debug else "release")
	if not FileAccess.file_exists(aar):
		push_error("Tester Feedback for Android: %s is missing." % aar)
	var path := OS.get_environment(ENV_CONFIG)
	if path.is_empty():
		path = str(get_option(OPTION_CONFIG))
	if path.is_empty():
		return  # The project may provide the Firebase values itself.
	var project_name := str(get_export_preset().get_project_setting("application/config/name"))
	var package := resolve_package(str(get_option("package/unique_name")), project_name)
	var xml := values_xml(FileAccess.get_file_as_string(path), package)
	if xml.is_empty():
		push_error("Tester Feedback for Android: no Android client for package '%s' in google-services.json." % package)
		return
	if not DirAccess.dir_exists_absolute("res://android/build"):
		push_error("Tester Feedback for Android: install the Android build template first.")
		return
	DirAccess.make_dir_recursive_absolute(VALUES_FILE.get_base_dir())
	var file := FileAccess.open(VALUES_FILE, FileAccess.WRITE)
	if file == null or not file.store_string(xml):
		push_error("Tester Feedback for Android: could not write %s." % VALUES_FILE)


## Runs after the Gradle build. The values do not stay in the project.
func _export_end() -> void:
	_remove_values()


static func _remove_values() -> void:
	if FileAccess.file_exists(VALUES_FILE) and DirAccess.remove_absolute(VALUES_FILE) != OK:
		push_error("Tester Feedback for Android: could not remove %s. Delete it before a store build." % VALUES_FILE)


## Replaces "$genname" (part of the default package name) the way Godot's Android export does.
static func resolve_package(package: String, project_name: String) -> String:
	var generated := ""
	for c in project_name.to_lower():
		if c in "abcdefghijklmnopqrstuvwxyz_" or (c in "0123456789" and not generated.is_empty()):
			generated += c
	return package.replace("$genname", generated if not generated.is_empty() else "noname")


## Manifest lines that remove the SDK's permissions, except those in [param wanted].
static func removed_permissions(wanted: PackedStringArray) -> String:
	var xml := ""
	for permission: String in SDK_PERMISSIONS:
		if permission not in wanted:
			xml += '<uses-permission android:name="%s" tools:node="remove" />' % permission
	return xml


## The permissions of SDK_PERMISSIONS that the export preset asks for.
func _wanted_permissions() -> PackedStringArray:
	var wanted := PackedStringArray()
	var custom: Variant = get_option("permissions/custom_permissions")
	if custom is PackedStringArray:
		for permission: String in custom:
			wanted.append(permission.strip_edges())
	for permission: String in SDK_PERMISSIONS:
		var option: String = SDK_PERMISSIONS[permission]
		if not option.is_empty() and get_option(option) == true:
			wanted.append(permission)
	return wanted


## The Android string resources Firebase reads at startup, or "" when the package is not in the file.
static func values_xml(json_text: String, package: String) -> String:
	var data: Variant = JSON.parse_string(json_text) if not json_text.is_empty() else null
	if not data is Dictionary:
		return ""
	var project: Dictionary = data.get("project_info", {})
	for client: Dictionary in data.get("client", []):
		var info: Dictionary = client.get("client_info", {})
		if info.get("android_client_info", {}).get("package_name", "") != package:
			continue
		var keys: Array = client.get("api_key", [])
		if keys.is_empty():
			return ""
		var values := {
			"google_app_id": info.get("mobilesdk_app_id", ""),
			"google_api_key": keys[0].get("current_key", ""),
			"project_id": project.get("project_id", ""),
			"gcm_defaultSenderId": project.get("project_number", ""),
		}
		var xml := '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
		for key: String in values:
			if str(values[key]).is_empty():
				return ""
			xml += '\t<string name="%s" translatable="false">%s</string>\n' % [key, str(values[key]).xml_escape()]
		return xml + "</resources>\n"
	return ""


func _get_android_libraries(_platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
	if not _is_enabled():
		return PackedStringArray()
	return PackedStringArray([AAR % ("debug" if debug else "release")])


func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
	return PackedStringArray([FIREBASE_SDK]) if _is_enabled() else PackedStringArray()


func _get_android_manifest_application_element_contents(_platform: EditorExportPlatform, _debug: bool) -> String:
	if not _is_enabled():
		return ""
	return '<meta-data android:name="org.godotengine.plugin.v2.AndroidTesterFeedbackLibrary" android:value="%s" />' % PLUGIN_CLASS


func _get_android_manifest_element_contents(_platform: EditorExportPlatform, _debug: bool) -> String:
	if not _is_enabled():
		return ""
	return '<uses-permission android:name="android.permission.DETECT_SCREEN_CAPTURE" />' \
		+ '<uses-permission android:name="android.permission.POST_NOTIFICATIONS" />' \
		+ removed_permissions(_wanted_permissions())
