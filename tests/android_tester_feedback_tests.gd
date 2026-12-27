extends SceneTree
## 独立アドオン addons/android_tester_feedback の検査（アプリの部品に依存しない。空のプロジェクトでも動く）
## 実行: godot --headless --path . --script tests/android_tester_feedback_tests.gd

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
	print("android_tester_feedback_tests: %d 件・失敗 %d" % [_count, _fails])
	quit(1 if _fails > 0 else 0)


func _test_export() -> void:
	_ok(Export.resolve_enabled(false, "", true) and not Export.resolve_enabled(false, "", false), "環境変数なしはプリセットに従う")
	_ok(not Export.resolve_enabled(true, "0", true) and Export.resolve_enabled(true, "1", false), "環境変数が優先")
	_ok(not Export.resolve_enabled(true, "false", true) and not Export.resolve_enabled(true, " 1 ", true) and not Export.resolve_enabled(true, "", true), "1 以外の指定は、混ざらない側（オフ）に倒す")
	var screen := Transform2D(0.0, Vector2(2, 2), 0.0, Vector2(100, 0))
	var full := Rect2(0, 0, 400, 200)
	_ok(Feedback.Annotator.to_canvas(Rect2(120, 0, 780, 400), screen, full) == Rect2(10, 0, 390, 200), "安全な範囲: 左右に黒帯がある画面でもずれない")
	_ok(Feedback.Annotator.to_canvas(Rect2(), screen, full) == full, "安全な範囲が取れないときは全体")
	var json := JSON.stringify({
		"project_info": {"project_id": "p&1", "project_number": "12"},
		"client": [
			{"client_info": {"mobilesdk_app_id": "other", "android_client_info": {"package_name": "a.b"}}, "api_key": [{"current_key": "x"}]},
			{"client_info": {"mobilesdk_app_id": "1:12:android:ab", "android_client_info": {"package_name": "a.b.c"}}, "api_key": [{"current_key": "k"}]},
		],
	})
	var xml := Export.values_xml(json, "a.b.c")
	_ok(xml.contains(">1:12:android:ab<") and xml.contains(">k<") and xml.contains(">12<") and not xml.contains("other"), "パッケージに合う値だけを書く")
	_ok(xml.contains("p&amp;1"), "XML の特殊文字を逃がす")
	_ok(Export.values_xml(json, "a.b.d") == "" and Export.values_xml("", "a.b.c") == "" and Export.values_xml("[]", "a.b.c") == "", "合わない・空・形が違うときは空")
	_ok(Export.resolve_package("com.example.$genname", "2 My Game_3!") == "com.example.mygame_3" and Export.resolve_package("com.example.$genname", "あ") == "com.example.noname" and Export.resolve_package("a.b.c", "x") == "a.b.c", "the default package name is resolved like Godot does")
	_ok(Export.removed_permissions([]).count("tools:node=\"remove\"") == 3, "the SDK's extra permissions are removed")
	var kept := Export.removed_permissions(["android.permission.READ_EXTERNAL_STORAGE"])
	_ok(kept.count("tools:node=\"remove\"") == 2 and not kept.contains("READ_EXTERNAL_STORAGE"), "a permission that the game asks for stays")
	var gradle := "res://android_plugin/androidtesterfeedback/build.gradle"
	if FileAccess.file_exists(gradle):
		_ok(FileAccess.get_file_as_string(gradle).contains(Export.FIREBASE_SDK.get_slice(":", 2)), "SDK と API の版がそろう")


func _test_node() -> void:
	var plain := Feedback.new()
	root.add_child(plain)
	var reasons: Array = []
	plain.failed.connect(func(r: String) -> void: reasons.append(r))
	_ok(not await plain.open() and reasons == ["unsupported_platform"] and not plain.is_available(), "Android 以外では理由を返して何もしない")
	_ok(not plain.open_with_image(Image.create(8, 8, false, Image.FORMAT_RGB8)) and not plain.is_open() and reasons.size() == 2, "送れないときは、画像を渡しても描く画面を開かない")
	plain.free()

	var bad := FakePlugin.new()
	bad.state = "firebase_not_configured"
	var off := Feedback.new()
	off.plugin_override = bad
	root.add_child(off)
	_ok(off.status() == "firebase_not_configured" and bad.calls.is_empty(), "設定なしでは検知を始めない")
	off.free()

	var with_note := Feedback.new()
	var note_plugin := FakePlugin.new()
	with_note.plugin_override = note_plugin
	with_note.show_notification = true
	root.add_child(with_note)
	var results: Array = []
	with_note.notification_result.connect(func(r: String) -> void: results.append(r))
	note_plugin.notification_result.emit("permission_denied")
	_ok(note_plugin.calls == ["start", ["notify", with_note.form_notice]] and results == ["permission_denied"], "通知: 起動時に許可と表示を頼み、結果を伝える")
	with_note.free()

	var fake := FakePlugin.new()
	var node := Feedback.new()
	node.plugin_override = fake
	node.pause_while_open = true
	root.add_child(node)
	var closed: Array = []
	node.closed.connect(func(sent: bool) -> void: closed.append(sent))
	_ok(fake.calls == ["start"] and node.can_detect_screenshots(), "起動時に検知を始める")
	node.detect_screenshots = false
	node.detect_screenshots = false
	node.detect_screenshots = true
	_ok(fake.calls == ["start", "stop", "start"], "detection follows the property at run time")
	fake.calls = ["start"]
	var image := Image.create(3000, 1500, false, Image.FORMAT_RGB8)
	node.open_with_image(image)
	_ok(node.is_open() and paused, "開いている間は止める（設定したとき）")
	node.open_with_image(image)
	_ok(node.get_child_count() == 1, "二重に開かない")
	_ok(image.get_width() == 3000, "渡された画像は変えない")
	node.cancel()
	await process_frame
	_ok(not node.is_open() and not paused and closed == [false] and fake.calls.size() == 1, "やめると送らずに閉じる")

	node.open_with_image(Image.create(3000, 1500, false, Image.FORMAT_RGB8))
	await process_frame
	var area: Control = node.find_child("DrawArea", true, false)
	var undo: Button = node.find_child("Undo", true, false)
	_ok(undo.disabled, "描く前は「戻す」を押せない")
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
	_ok(stroke[0].is_equal_approx(Vector2(480, 240)) and stroke[1].is_equal_approx(Vector2(1920, 960)), "画像の座標で持ち、はみ出しは縁で止める")
	_ok(not undo.disabled, "描いたら「戻す」を押せる")
	undo.pressed.emit()
	_ok(area.strokes.is_empty() and undo.disabled, "「戻す」で消える")
	(node.find_child("Next", true, false) as Button).pressed.emit()
	await process_frame
	var sent: Variant = fake.calls[-1]
	_ok(sent is Array and closed[-1] == true and not node.is_open(), "描かなくても送れる")
	if sent is Array:
		var saved := Image.load_from_file(sent[0])
		_ok(str(sent[0]).is_absolute_path() and not str(sent[0]).begins_with("user://") and saved != null and saved.get_size() == Vector2i(1920, 960), "絶対パスの画像を縮めて渡す")
	# 描いてから「次へ」→ 画像ができる直前に「やめる」
	fake.calls.clear()
	closed.clear()
	node.open_with_image(Image.create(64, 32, false, Image.FORMAT_RGB8))
	await process_frame
	var again: Control = node.find_child("DrawArea", true, false)
	again.strokes.append(PackedVector2Array([Vector2(1, 1), Vector2(9, 9)]))
	# 先につないでおくと、2 フレーム目で、画像を渡す処理より前に呼ばれる
	var frames := [0]
	var cancel_on_second := func() -> void:
		frames[0] += 1
		if frames[0] == 2:
			node.cancel()
	process_frame.connect(cancel_on_second)
	(node.find_child("Next", true, false) as Button).pressed.emit()
	for i in 4: await process_frame
	process_frame.disconnect(cancel_on_second)
	_ok(fake.calls.is_empty() and closed == [false], "「次へ」の直後にやめたら送らない")

	var failures: Array = []
	node.failed.connect(func(r: String) -> void: failures.append(r))
	fake.feedback_failed.emit()
	_ok(failures == ["start_failed"], "フォームを開けなかったことを伝える")
	fake.calls.clear()
	_ok(not node.open_with_image(null) and not node.open_with_image(Image.new()) and failures.slice(1) == ["capture_failed", "capture_failed"], "空の画像は断る")
	closed.clear()
	node.open_with_image(Image.create(8, 8, false, Image.FORMAT_RGB8))
	root.remove_child(node)
	_ok(closed == [false] and not paused, "開いたまま外しても、閉じたことを伝えて再開する")
	_ok(not await node.open() and failures[-1] == "capture_failed", "木の外では開かない")
	_ok(fake.calls == ["stop"] and fake.screenshot_detected.get_connections().is_empty(), "外すと検知を止め、合図も切る")
	root.add_child(node)
	_ok(fake.calls == ["stop", "start"] and fake.screenshot_detected.get_connections().size() == 1, "戻すと検知を 1 回だけ始める")
	node.open()
	_ok(not node.open_with_image(Image.create(8, 8, false, Image.FORMAT_RGB8)), "撮る途中に別の画像で開かない")
	root.remove_child(node)
	await process_frame
	await process_frame
	await process_frame
	_ok(not node._busy and not node.is_open(), "撮る途中で外しても固まらない")

	# 実機では、同じ名前の Java 側の部品がクラスを隠し、.new() が失敗する（0.18.0 で起きた）
	var classes := ProjectSettings.get_global_class_list().map(func(c: Dictionary) -> String: return c["class"])
	_ok("AndroidTesterFeedback" in classes and Feedback.SINGLETON not in classes, "Java 側の部品の名前が、クラス名と重ならない")
	_ok(FileAccess.get_file_as_string("res://addons/android_tester_feedback/export_plugin.gd").contains("plugin.v2.%s\"" % Feedback.SINGLETON), "書き出しの宣言と名前がそろう")
	var java := "res://android_plugin/androidtesterfeedback/src/main/java/io/github/youaoi/androidtesterfeedback/AndroidTesterFeedbackPlugin.java"
	if FileAccess.file_exists(java):
		_ok(FileAccess.get_file_as_string(java).contains("return \"%s\";" % Feedback.SINGLETON), "Java の getPluginName と名前がそろう")

	DirAccess.make_dir_recursive_absolute(Feedback.IMAGE_DIR)
	var stale := Feedback.IMAGE_DIR.path_join("old.png")
	FileAccess.open(stale, FileAccess.WRITE).store_string("x")
	var fresh := Feedback.new()
	root.add_child(fresh)
	_ok(not FileAccess.file_exists(stale), "前回の画像は起動時に消す")
	fresh.free()
	node.free()
