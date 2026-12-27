class_name AndroidTesterFeedback
extends Node
## Lets a tester draw on a screenshot and send it with Firebase App Distribution (Android).
##
## Add this node to a scene that stays loaded. When the tester takes a screenshot (Android 14
## or later), or when you call [method open], the drawing screen opens. After "Next", Firebase
## shows its own form for the comment, signs the tester in and sends the report.
## On other platforms and in builds without the Android library, the node does nothing.

## The drawing screen opened.
signal opened
## The drawing screen closed. [param submitted] is true when the image went to Firebase's form.
signal closed(submitted: bool)
## Feedback could not start. [param reason] is one of the STATUS_ values, "capture_failed",
## "save_failed" or "start_failed" (after [signal closed]).
signal failed(reason: String)
## The outcome of the notification: "shown", "permission_denied" or "failed".
signal notification_result(result: String)

const Annotator := preload("annotator.gd")
## The name of the Java plugin. It must differ from every class_name: a singleton with the same
## name hides the class on the device, and AndroidTesterFeedback.new() fails there.
const SINGLETON := "AndroidTesterFeedbackLibrary"
const STATUS_READY := "ready"
## Not running on Android.
const STATUS_UNSUPPORTED := "unsupported_platform"
## The Android library is not in this build (store build, or the export option is off).
const STATUS_MISSING := "plugin_missing"
## The Firebase values are not in this build.
const STATUS_NOT_CONFIGURED := "firebase_not_configured"
const IMAGE_DIR := "user://android_tester_feedback"
## The longest side of the image that is sent.
const MAX_IMAGE_SIDE := 1920

## Open the drawing screen when the tester takes a screenshot (Android 14 or later).
@export var detect_screenshots := true:
	set(value):
		if value == detect_screenshots:
			return
		detect_screenshots = value
		if _connected != null:
			_connected.call("start_capture_detection" if value else "stop_capture_detection")
## Also keep a feedback notification while the game runs. Android 13 or later asks the tester for
## the notification permission first. Tapping it uses Firebase's own screenshot, without drawing.
@export var show_notification := false
## Shown above Firebase's comment field. Tell the tester what is collected and who receives it.
@export_multiline var form_notice := "Your comment, the screenshot and your tester account are sent to the developer."
## Pause the scene tree while the drawing screen is open. Leave it off for online games.
@export var pause_while_open := false
## Theme of the drawing screen, for example to set a font. Optional.
@export var theme: Theme
@export var accent_color := Color("0f766e")
@export var pen_color := Color("e02020")
## The canvas layer of the drawing screen.
@export var layer := 128
@export_group("Texts")
@export var text_title := "Circle the problem"
@export var text_undo := "Undo"
@export var text_clear := "Clear"
@export var text_cancel := "Cancel"
@export var text_next := "Next"

## Replaces the Android library in tests.
var plugin_override: Object

var _annotator: Annotator
var _connected: Object
var _busy := false
var _paused_by_us := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_remove_images()
	if show_notification and is_available():
		_plugin().call("show_notification", form_notice)


func _enter_tree() -> void:
	_connected = _plugin() if is_available() else null
	if _connected == null:
		return
	_connected.connect("screenshot_detected", _on_screenshot_detected)
	_connected.connect("notification_result", _on_notification_result)
	_connected.connect("feedback_failed", _on_feedback_failed)
	if detect_screenshots:
		_connected.call("start_capture_detection")


func _exit_tree() -> void:
	cancel()
	if _connected == null:
		return
	_connected.call("stop_capture_detection")
	_connected.disconnect("screenshot_detected", _on_screenshot_detected)
	_connected.disconnect("notification_result", _on_notification_result)
	_connected.disconnect("feedback_failed", _on_feedback_failed)
	_connected = null


## "ready", or the reason why feedback cannot be sent in this build.
func status() -> String:
	if plugin_override == null and OS.get_name() != "Android":
		return STATUS_UNSUPPORTED
	var plugin := _plugin()
	# Do not test the methods with has_method(): it is always false for methods of a Java plugin.
	return str(plugin.call("get_status")) if plugin != null else STATUS_MISSING


func is_available() -> bool:
	return status() == STATUS_READY


## Whether this device reports screenshots. When false, offer a button that calls [method open].
func can_detect_screenshots() -> bool:
	return is_available() and bool(_plugin().call("can_detect_capture"))


## Shows a short Android message. Does nothing when feedback is not available.
func show_toast(text: String) -> void:
	if is_available():
		_plugin().call("show_toast", text)


func is_open() -> bool:
	return _annotator != null


## Captures the game and opens the drawing screen. Returns false when it cannot open.
func open() -> bool:
	if _busy or is_open():
		return false
	var state := status()
	if state != STATUS_READY:
		failed.emit(state)
		return false
	if not is_inside_tree():
		failed.emit("capture_failed")
		return false
	_busy = true
	var tree := get_tree()
	# Wait two frames so that a menu hidden just before this call is gone from the image. Do not wait
	# for frame_post_draw: in low processor mode it never comes while nothing changes on screen.
	await tree.process_frame
	await tree.process_frame
	var image := _capture() if is_inside_tree() else null
	_busy = false
	return open_with_image(image)


## Opens the drawing screen with an image that you captured yourself. Returns false when it cannot open.
func open_with_image(image: Image) -> bool:
	if _busy or is_open():
		return false
	var state := status()
	if state != STATUS_READY:
		failed.emit(state)
		return false
	if image == null or image.is_empty() or not is_inside_tree():
		failed.emit("capture_failed")
		return false
	_annotator = Annotator.new()
	_annotator.setup(_fit(image), {
		"title": text_title, "undo": text_undo, "clear": text_clear,
		"cancel": text_cancel, "next": text_next,
	}, theme, accent_color, pen_color)
	_annotator.layer = layer
	_annotator.cancelled.connect(cancel)
	_annotator.submitted.connect(_submit)
	add_child(_annotator)
	if pause_while_open and not get_tree().paused:
		_paused_by_us = true
		get_tree().paused = true
	opened.emit()
	return true


## Closes the drawing screen without sending. Call it for the Android back button.
func cancel() -> void:
	if is_open():
		_close_annotator()
		closed.emit(false)


func _submit(image: Image) -> void:
	_close_annotator()
	var path := _save(image)
	if path.is_empty():
		failed.emit("save_failed")
		closed.emit(false)
		return
	_plugin().call("start_feedback", ProjectSettings.globalize_path(path), form_notice)
	closed.emit(true)


func _close_annotator() -> void:
	if _annotator != null:
		_annotator.queue_free()
		_annotator = null
	if _paused_by_us:
		_paused_by_us = false
		get_tree().paused = false


func _on_screenshot_detected() -> void:
	if detect_screenshots:
		open()


func _on_notification_result(result: String) -> void:
	notification_result.emit(result)


func _on_feedback_failed() -> void:
	failed.emit("start_failed")


func _capture() -> Image:
	var image := get_viewport().get_texture().get_image()
	# With HDR 2D the viewport holds linear colors, which would look too dark in the PNG.
	if image != null and not image.is_empty() and get_viewport().use_hdr_2d:
		image.convert(Image.FORMAT_RGBA8)
		image.linear_to_srgb()
	return image


static func _remove_images() -> void:
	if DirAccess.dir_exists_absolute(IMAGE_DIR):
		for old in DirAccess.get_files_at(IMAGE_DIR):
			DirAccess.remove_absolute(IMAGE_DIR.path_join(old))


## Firebase reads the file after this call returns, so it is removed on the next report or start.
func _save(image: Image) -> String:
	if image == null or DirAccess.make_dir_recursive_absolute(IMAGE_DIR) != OK:
		return ""
	_remove_images()
	var path := IMAGE_DIR.path_join("feedback_%d.png" % Time.get_ticks_msec())
	return path if image.save_png(path) == OK else ""


static func _fit(image: Image) -> Image:
	var side := maxi(image.get_width(), image.get_height())
	if side > MAX_IMAGE_SIDE:
		var scale := float(MAX_IMAGE_SIDE) / side
		image = image.duplicate()  # Keep the caller's image as it is.
		image.resize(roundi(image.get_width() * scale), roundi(image.get_height() * scale), Image.INTERPOLATE_BILINEAR)
	return image


func _plugin() -> Object:
	if plugin_override != null:
		return plugin_override
	return Engine.get_singleton(SINGLETON) if Engine.has_singleton(SINGLETON) else null
