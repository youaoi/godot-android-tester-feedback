extends Control
## Demo: something to draw on, a button for devices that cannot detect screenshots, and a log.

@onready var _feedback: FirebaseTesterFeedback = $Feedback
@onready var _status: Label = %Status
@onready var _log: Label = %Log
@onready var _send: Button = %Send
var _lines: PackedStringArray = []


func _ready() -> void:
	_send.pressed.connect(_feedback.open)
	_send.disabled = not _feedback.is_available()
	_status.text = "Status: %s\nDetects screenshots: %s" % [
			_feedback.status(), "yes" if _feedback.can_detect_screenshots() else "no"]
	_feedback.opened.connect(_add_line.bind("opened"))
	_feedback.closed.connect(func(submitted: bool) -> void: _add_line("closed (submitted: %s)" % submitted))
	_feedback.failed.connect(func(reason: String) -> void: _add_line("failed: " + reason))
	_feedback.notification_result.connect(func(result: String) -> void: _add_line("notification: " + result))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and _feedback.is_open():
		_feedback.cancel()


func _add_line(text: String) -> void:
	print("[demo] ", text)
	_lines.append(text)
	_log.text = "\n".join(_lines.slice(-6))
