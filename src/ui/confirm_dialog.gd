class_name ConfirmDialog
extends UiScreen
## Small modal question with one button per answer.
## Emits chosen(id) once. The first choice gets focus, so list a safe one first.
## Cancel input answers "cancel".

signal chosen(choice_id: String)

const DIALOG_WIDTH: float = 420.0

var _choices: Array[Dictionary] = []
var _buttons: Array[Button] = []
var _answered: bool = false


## Each choice is { "id": String, "label": String }.
func configure(title: String, body: String, choices: Array[Dictionary]) -> void:
	_choices = choices.duplicate(true)
	theme = TacticalUiTheme.build_theme()

	var scrim: ColorRect = ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.0, 0.0, 0.0, 0.6)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scrim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(DIALOG_WIDTH, 0.0)
	center.add_child(panel)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)

	var title_label: Label = Label.new()
	title_label.text = title
	title_label.add_theme_font_size_override("font_size", 20)
	column.add_child(title_label)

	var body_label: Label = Label.new()
	body_label.text = body
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(body_label)

	for choice: Dictionary in _choices:
		var btn: Button = Button.new()
		btn.text = String(choice.get("label", ""))
		btn.focus_mode = Control.FOCUS_ALL
		btn.pressed.connect(_answer.bind(String(choice.get("id", ""))))
		column.add_child(btn)
		_buttons.append(btn)


func on_pushed() -> void:
	if not _buttons.is_empty():
		UiScreen.focus_deferred(_buttons[0])


func get_choice_ids() -> PackedStringArray:
	var ids: PackedStringArray = PackedStringArray()
	for choice: Dictionary in _choices:
		ids.append(String(choice.get("id", "")))
	return ids


func handle_semantic_action(action: String) -> bool:
	match action:
		"move_up", "move_left":
			_move_focus(-1)
		"move_down", "move_right":
			_move_focus(1)
		"confirm":
			var idx: int = _focused_index()
			if idx >= 0:
				_answer(String(_choices[idx].get("id", "")))
		"cancel", "pause":
			_answer("cancel")
	return true


func _focused_index() -> int:
	for i: int in range(_buttons.size()):
		if _buttons[i].has_focus():
			return i
	return -1


func _move_focus(step: int) -> void:
	if _buttons.is_empty():
		return
	var idx: int = _focused_index()
	_buttons[posmod(idx + step, _buttons.size()) if idx >= 0 else 0].grab_focus()


func _answer(choice_id: String) -> void:
	if _answered:
		return
	_answered = true
	chosen.emit(choice_id)
