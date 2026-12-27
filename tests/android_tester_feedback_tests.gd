extends SceneTree
## Checks for addons/android_tester_feedback. They need no device and no other part of a project.
## Run: godot --headless --path . --script tests/android_tester_feedback_tests.gd

const Feedback := preload("res://addons/android_tester_feedback/android_tester_feedback.gd")
const Export := preload("res://addons/android_tester_feedback/export_plugin.gd")
var _fails := 0
var _count := 0


class FakePlugin:
	extends RefCounted
	signal screenshot_detected
	signal notification_result(result: String)
	signal feedback_failed
	var state := "ready"
	var calls: Array = []
	func get_status() -> String: return state
	func can_detect_capture() -> bool: return true
	func start_capture_detection() -> void: calls.append("start")
	func show_notification(notice: String) -> void: calls.append(["notify", notice])
	func stop_capture_detection() -> void: calls.append("stop")
	func start_feedback(path: String, notice: String) -> void: calls.append([path, notice])


func _ok(cond: bool, what: String) -> void:
	_count += 1
	if not cond:
		_fails += 1
		printerr("NG: ", what)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_export()
	await _test_node()
	print("android_tester_feedback_tests: %d checks, %d failed" % [_count, _fails])
	quit(1 if _fails > 0 else 0)


func _test_export() -> void:
	_ok(Export.resolve_enabled(false, "", true) and not Export.resolve_enabled(false, "", false), "without the environment variable, the preset decides")
	_ok(not Export.resolve_enabled(true, "0", true) and Export.resolve_enabled(true, "1", false), "the environment variable wins")
	_ok(not Export.resolve_enabled(true, "false", true) and not Export.resolve_enabled(true, " 1 ", true) and not Export.resolve_enabled(true, "", true), "any value other than 1 is off")
	var screen := Transform2D(0.0, Vector2(2, 2), 0.0, Vector2(100, 0))
	var full := Rect2(0, 0, 400, 200)
	_ok(Feedback.Annotator.to_canvas(Rect2(120, 0, 780, 400), screen, full) == Rect2(10, 0, 390, 200), "safe area: correct on a screen with black bars")
	_ok(Feedback.Annotator.to_canvas(Rect2(), screen, full) == full, "safe area: the whole screen when it is unknown")
	var json := JSON.stringify({
		"project_info": {"project_id": "p&1", "project_number": "12"},
		"client": [
			{"client_info": {"mobilesdk_app_id": "other", "android_client_info": {"package_name": "a.b"}}, "api_key": [{"current_key": "x"}]},
			{"client_info": {"mobilesdk_app_id": "1:12:android:ab", "android_client_info": {"package_name": "a.b.c"}}, "api_key": [{"current_key": "k"}]},
		],
	})
	var xml := Export.values_xml(json, "a.b.c")
	_ok(xml.contains(">1:12:android:ab<") and xml.contains(">k<") and xml.contains(">12<") and not xml.contains("other"), "only the values of the matching package are written")
	_ok(xml.contains("p&amp;1"), "XML special characters are escaped")
	_ok(Export.values_xml(json, "a.b.d") == "" and Export.values_xml("", "a.b.c") == "" and Export.values_xml("[]", "a.b.c") == "", "no match, no text or another shape gives nothing")
	_ok(Export.resolve_package("com.example.$genname", "2 My Game_3!") == "com.example.mygame_3" and Export.resolve_package("com.example.$genname", "あ") == "com.example.noname" and Export.resolve_package("a.b.c", "x") == "a.b.c", "the default package name is resolved like Godot does")
	_ok(Export.removed_permissions([]).count("tools:node=\"remove\"") == 3, "the SDK's extra permissions are removed")
	var kept := Export.removed_permissions(["android.permission.READ_EXTERNAL_STORAGE"])
	_ok(kept.count("tools:node=\"remove\"") == 2 and not kept.contains("READ_EXTERNAL_STORAGE"), "a permission that the game asks for stays")
	var gradle := "res://android_plugin/androidtesterfeedback/build.gradle"
	if FileAccess.file_exists(gradle):
		_ok(FileAccess.get_file_as_string(gradle).contains(Export.FIREBASE_SDK.get_slice(":", 2)), "the SDK and API versions match")


func _test_node() -> void:
	var plain := Feedback.new()
	root.add_child(plain)
	var reasons: Array = []
	plain.failed.connect(func(r: String) -> void: reasons.append(r))
	_ok(not await plain.open() and reasons == ["unsupported_platform"] and not plain.is_available(), "outside Android it gives the reason and does nothing")
	_ok(not plain.open_with_image(Image.create(8, 8, false, Image.FORMAT_RGB8)) and not plain.is_open() and reasons.size() == 2, "when feedback cannot be sent, an image does not open the drawing screen")
	plain.free()

	var bad := FakePlugin.new()
	bad.state = "firebase_not_configured"
	var off := Feedback.new()
	off.plugin_override = bad
	root.add_child(off)
	_ok(off.status() == "firebase_not_configured" and bad.calls.is_empty(), "without Firebase values, detection does not start")
	off.free()

	var with_note := Feedback.new()
	var note_plugin := FakePlugin.new()
	with_note.plugin_override = note_plugin
	with_note.show_notification = true
	root.add_child(with_note)
	var results: Array = []
	with_note.notification_result.connect(func(r: String) -> void: results.append(r))
	note_plugin.notification_result.emit("permission_denied")
	_ok(note_plugin.calls == ["start", ["notify", with_note.form_notice]] and results == ["permission_denied"], "the notification is requested at the start and its result is reported")
	with_note.free()

	var fake := FakePlugin.new()
	var node := Feedback.new()
	node.plugin_override = fake
	node.pause_while_open = true
	root.add_child(node)
	var closed: Array = []
	node.closed.connect(func(sent: bool) -> void: closed.append(sent))
	_ok(fake.calls == ["start"] and node.can_detect_screenshots(), "detection starts with the node")
	node.detect_screenshots = false
	node.detect_screenshots = false
	node.detect_screenshots = true
	_ok(fake.calls == ["start", "stop", "start"], "detection follows the property at run time")
	fake.calls = ["start"]
	var image := Image.create(3000, 1500, false, Image.FORMAT_RGB8)
	node.open_with_image(image)
	_ok(node.is_open() and paused, "the tree pauses while the screen is open, when set")
	node.open_with_image(image)
	_ok(node.get_child_count() == 1, "it does not open twice")
	_ok(image.get_width() == 3000, "the caller's image is not changed")
	node.cancel()
	await process_frame
	_ok(not node.is_open() and not paused and closed == [false] and fake.calls.size() == 1, "Cancel closes without sending")

	node.open_with_image(Image.create(3000, 1500, false, Image.FORMAT_RGB8))
	await process_frame
	var area: Control = node.find_child("DrawArea", true, false)
	var undo: Button = node.find_child("Undo", true, false)
	_ok(undo.disabled, "Undo is disabled before drawing")
	for step: Array in [[true, 0.25], [false, 0.25]]:
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = step[0]
		press.position = area.size * step[1]
		area._gui_input(press)
		if step[0]:
			var move := InputEventMouseMotion.new()
			move.position = area.size * 2.0
			area._gui_input(move)
	var stroke: PackedVector2Array = area.strokes[0]
	_ok(stroke[0].is_equal_approx(Vector2(480, 240)) and stroke[1].is_equal_approx(Vector2(1920, 960)), "strokes use image coordinates and stop at the edge")
	_ok(not undo.disabled, "Undo is enabled after drawing")
	undo.pressed.emit()
	_ok(area.strokes.is_empty() and undo.disabled, "Undo removes the stroke")
	(node.find_child("Next", true, false) as Button).pressed.emit()
	await process_frame
	var sent: Variant = fake.calls[-1]
	_ok(sent is Array and closed[-1] == true and not node.is_open(), "an image without strokes can be sent")
	if sent is Array:
		var saved := Image.load_from_file(sent[0])
		_ok(str(sent[0]).is_absolute_path() and not str(sent[0]).begins_with("user://") and saved != null and saved.get_size() == Vector2i(1920, 960), "a scaled image is passed with an absolute path")
	# Draw, press Next, then cancel just before the image is ready.
	fake.calls.clear()
	closed.clear()
	node.open_with_image(Image.create(64, 32, false, Image.FORMAT_RGB8))
	await process_frame
	var again: Control = node.find_child("DrawArea", true, false)
	again.strokes.append(PackedVector2Array([Vector2(1, 1), Vector2(9, 9)]))
	# Connected first, so on the second frame it runs before the image is passed on.
	var frames := [0]
	var cancel_on_second := func() -> void:
		frames[0] += 1
		if frames[0] == 2:
			node.cancel()
	process_frame.connect(cancel_on_second)
	(node.find_child("Next", true, false) as Button).pressed.emit()
	for i in 4: await process_frame
	process_frame.disconnect(cancel_on_second)
	_ok(fake.calls.is_empty() and closed == [false], "nothing is sent after a cancel right after Next")

	var failures: Array = []
	node.failed.connect(func(r: String) -> void: failures.append(r))
	fake.feedback_failed.emit()
	_ok(failures == ["start_failed"], "a form that did not open is reported")
	fake.calls.clear()
	_ok(not node.open_with_image(null) and not node.open_with_image(Image.new()) and failures.slice(1) == ["capture_failed", "capture_failed"], "an empty image is refused")
	closed.clear()
	node.open_with_image(Image.create(8, 8, false, Image.FORMAT_RGB8))
	root.remove_child(node)
	_ok(closed == [false] and not paused, "removing the node while open reports the close and unpauses")
	_ok(not await node.open() and failures[-1] == "capture_failed", "it does not open outside the tree")
	_ok(fake.calls == ["stop"] and fake.screenshot_detected.get_connections().is_empty(), "removing the node stops detection and disconnects")
	root.add_child(node)
	_ok(fake.calls == ["stop", "start"] and fake.screenshot_detected.get_connections().size() == 1, "adding the node back starts detection once")
	node.open()
	_ok(not node.open_with_image(Image.create(8, 8, false, Image.FORMAT_RGB8)), "another image does not open during a capture")
	root.remove_child(node)
	await process_frame
	await process_frame
	await process_frame
	_ok(not node._busy and not node.is_open(), "removing the node during a capture does not block it")

	# On a device, a Java plugin with the same name hides the class and .new() fails.
	var classes := ProjectSettings.get_global_class_list().map(func(c: Dictionary) -> String: return c["class"])
	_ok("AndroidTesterFeedback" in classes and Feedback.SINGLETON not in classes, "the Java plugin's name differs from every class name")
	_ok(FileAccess.get_file_as_string("res://addons/android_tester_feedback/export_plugin.gd").contains("plugin.v2.%s\"" % Feedback.SINGLETON), "the export declares the same plugin name")
	var java := "res://android_plugin/androidtesterfeedback/src/main/java/io/github/youaoi/androidtesterfeedback/AndroidTesterFeedbackPlugin.java"
	if FileAccess.file_exists(java):
		_ok(FileAccess.get_file_as_string(java).contains("return \"%s\";" % Feedback.SINGLETON), "getPluginName in Java returns the same name")

	DirAccess.make_dir_recursive_absolute(Feedback.IMAGE_DIR)
	var stale := Feedback.IMAGE_DIR.path_join("old.png")
	FileAccess.open(stale, FileAccess.WRITE).store_string("x")
	var fresh := Feedback.new()
	root.add_child(fresh)
	_ok(not FileAccess.file_exists(stale), "the previous image is removed at the start")
	fresh.free()
	node.free()
