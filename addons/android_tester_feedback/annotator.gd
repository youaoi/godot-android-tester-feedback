extends CanvasLayer
## The drawing screen: the captured image, one pen, and Undo / Clear / Cancel / Next.

signal cancelled
signal submitted(image: Image)

const BACKGROUND := Color("efede8")
const INK := Color("1d2129")
const QUIET := Color("5b6470")

var _image: Image
var _texts: Dictionary
var _theme: Theme
var _accent: Color
var _pen: Color
var _root: Panel
var _title: Label
var _canvas: DrawArea
var _undo: Button
var _clear: Button
var _cancel: Button
var _next: Button


## Shows the image and draws strokes on it. Points are kept in image pixels.
class DrawArea:
	extends Control
	signal changed
	var texture: Texture2D
	var pen := Color.RED
	var strokes: Array[PackedVector2Array] = []
	var _drawing := false

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_drawing = event.pressed
			if _drawing:
				strokes.append(PackedVector2Array([_to_image(event.position)]))
				queue_redraw()
				changed.emit()
			accept_event()
		elif event is InputEventMouseMotion and _drawing:
			var point := _to_image(event.position)
			var stroke := strokes[-1]
			if stroke[-1].distance_to(point) >= _pen_width() * 0.4:
				stroke.append(point)
				strokes[-1] = stroke
				queue_redraw()
			accept_event()

	func undo() -> void:
		if not strokes.is_empty():
			_drawing = false
			strokes.pop_back()
			queue_redraw()
			changed.emit()

	func clear() -> void:
		_drawing = false
		strokes.clear()
		queue_redraw()
		changed.emit()

	func _pen_width() -> float:
		return maxf(texture.get_width(), texture.get_height()) * 0.006

	func _to_image(at: Vector2) -> Vector2:
		return at.clamp(Vector2.ZERO, size) * texture.get_size() / size

	func _draw() -> void:
		draw_texture_rect(texture, Rect2(Vector2.ZERO, size), false)
		var width := _pen_width()
		draw_set_transform(Vector2.ZERO, 0.0, size / texture.get_size())
		# A white edge keeps the pen visible on every background.
		for pass_style: Array in [[width * 1.8, Color.WHITE], [width, pen]]:
			for stroke in strokes:
				for point in stroke:
					draw_circle(point, pass_style[0] * 0.5, pass_style[1], true, -1.0, true)
				if stroke.size() > 1:
					draw_polyline(stroke, pass_style[1], pass_style[0], true)


func setup(image: Image, texts: Dictionary, ui_theme: Theme, accent: Color, pen: Color) -> void:
	_image = image
	_texts = texts
	_theme = ui_theme
	_accent = accent
	_pen = pen


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Panel.new()
	_root.theme = _theme
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_theme_stylebox_override("panel", _box(BACKGROUND, 0))
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_title = Label.new()
	_title.text = _texts["title"]
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.add_theme_color_override("font_color", INK)
	_root.add_child(_title)
	_canvas = DrawArea.new()
	_canvas.name = "DrawArea"
	_canvas.texture = ImageTexture.create_from_image(_image)
	_canvas.pen = _pen
	_canvas.clip_contents = true
	_canvas.changed.connect(_refresh)
	_root.add_child(_canvas)
	_undo = _button("Undo", _texts["undo"], _canvas.undo)
	_clear = _button("Clear", _texts["clear"], _canvas.clear)
	_cancel = _button("Cancel", _texts["cancel"], cancelled.emit)
	_next = _button("Next", _texts["next"], _finish)
	_root.resized.connect(_layout)
	_layout()
	_refresh()


func _button(node_name: String, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.clip_text = true
	button.pressed.connect(action)
	_root.add_child(button)
	return button


func _refresh() -> void:
	_undo.disabled = _canvas.strokes.is_empty()
	_clear.disabled = _undo.disabled


## Wide screens put the buttons in a column on the right. Tall screens put them below the image.
func _layout() -> void:
	var area := _safe_rect()
	var unit := minf(_root.size.x, _root.size.y) / 1080.0
	var gap := 24.0 * unit
	var button_height := 120.0 * unit
	area = area.grow(-gap * 1.5)
	_style(unit)
	var wide := area.size.x > area.size.y
	var column := 380.0 * unit
	var title_height := (72.0 if wide else 110.0) * unit
	var space := area
	if wide:
		space.size.x -= column + gap
	else:
		space.size.y -= (button_height + gap) * 2.0
	_place(_title, Rect2(space.position, Vector2(space.size.x, title_height)))
	space.position.y += title_height
	space.size.y -= title_height
	var image_size := Vector2(_image.get_size())
	var shown := image_size * minf(space.size.x / image_size.x, space.size.y / image_size.y)
	_place(_canvas, Rect2(space.position + Vector2((space.size.x - shown.x) * 0.5, 0.0), shown))
	if wide:
		var x := area.end.x - column
		var cell := Vector2(column, button_height)
		_place(_undo, Rect2(Vector2(x, area.position.y), cell))
		_place(_clear, Rect2(Vector2(x, area.position.y + button_height + gap), cell))
		_place(_cancel, Rect2(Vector2(x, area.end.y - button_height * 2.0 - gap), cell))
		_place(_next, Rect2(Vector2(x, area.end.y - button_height), cell))
	else:
		var cell := Vector2((area.size.x - gap) * 0.5, button_height)
		var right := area.position.x + cell.x + gap
		var top := area.end.y - button_height * 2.0 - gap
		_place(_undo, Rect2(Vector2(area.position.x, top), cell))
		_place(_clear, Rect2(Vector2(right, top), cell))
		_place(_cancel, Rect2(Vector2(area.position.x, top + button_height + gap), cell))
		_place(_next, Rect2(Vector2(right, top + button_height + gap), cell))


func _place(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = rect.size


func _style(unit: float) -> void:
	var radius := roundi(18.0 * unit)
	_title.add_theme_font_size_override("font_size", roundi(44.0 * unit))
	for button: Button in [_undo, _clear, _cancel, _next]:
		var main := button == _next
		button.add_theme_font_size_override("font_size", roundi((44.0 if main else 40.0) * unit))
		var normal := _box(_accent, radius) if main else _box(Color.TRANSPARENT, radius)
		if button == _undo or button == _clear:
			normal.border_color = QUIET
			normal.set_border_width_all(maxi(1, roundi(2.0 * unit)))
		var pressed := normal.duplicate() as StyleBoxFlat
		pressed.bg_color = _accent.darkened(0.2) if main else Color(QUIET, 0.15)
		var focus := _box(Color.TRANSPARENT, radius)
		focus.border_color = INK
		focus.set_border_width_all(maxi(2, roundi(4.0 * unit)))
		button.add_theme_stylebox_override("normal", normal)
		button.add_theme_stylebox_override("hover", normal)
		button.add_theme_stylebox_override("pressed", pressed)
		button.add_theme_stylebox_override("hover_pressed", pressed)
		button.add_theme_stylebox_override("disabled", _box(Color("e6e7ea"), radius))
		button.add_theme_stylebox_override("focus", focus)
		for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			button.add_theme_color_override(state, Color.WHITE if main else QUIET)
		button.add_theme_color_override("font_disabled_color", Color("9aa0aa"))


static func _box(color: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	return box


## The part of the screen without cutouts and rounded corners, in canvas units.
func _safe_rect() -> Rect2:
	var full := Rect2(Vector2.ZERO, _root.size)
	if not OS.has_feature("mobile"):
		return full
	return to_canvas(Rect2(DisplayServer.get_display_safe_area()), get_viewport().get_final_transform(), full)


## Converts screen pixels to canvas units, with the black bars of the "keep" stretch aspects in mind.
static func to_canvas(safe: Rect2, screen: Transform2D, full: Rect2) -> Rect2:
	if is_zero_approx(screen.determinant()):
		return full
	var result := full.intersection(screen.affine_inverse() * safe)
	return result if result.has_area() else full


## Draws the image with the strokes at the image's own size.
func _finish() -> void:
	_next.disabled = true
	if _canvas.strokes.is_empty():
		submitted.emit(_image)
		return
	var viewport := SubViewport.new()
	viewport.size = _image.get_size()
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	var copy := DrawArea.new()
	copy.texture = _canvas.texture
	copy.pen = _pen
	copy.strokes = _canvas.strokes.duplicate(true)  # Edits during the wait must not change the image.
	copy.size = _image.get_size()
	viewport.add_child(copy)
	add_child(viewport)
	var tree := get_tree()
	await tree.process_frame
	await tree.process_frame
	# Cancel may come in the same frame, just before this line runs. Then nothing must be sent or read back.
	if not is_inside_tree() or is_queued_for_deletion():
		viewport.queue_free()
		return
	var result := viewport.get_texture().get_image()
	viewport.queue_free()
	submitted.emit(result)
