class_name ConfirmDialog
extends UiScreen
## Small modal question with one button per answer.
## Emits chosen(id) once. The first choice gets focus, so list a safe one first.
## Cancel input answers "cancel".

signal chosen(choice_id: String)

const DIALOG_WIDTH: float = 420.0

var _title: String = ""
var _body: String = ""
var _choices: Array[Dictionary] = []
var _buttons: Array[Button] = []
var _answered: bool = false


## Each choice is { "id": String, "label": String }.
func configure(title: String, body: String, choices: Array[Dictionary]) -> void:
	_title = title
	_body = body
	_choices = choices.duplicate(true)
	theme = TacticalUiTheme.build_theme()
	_build()


func on_skin_changed() -> void:
	if theme != null:
		_build()


func _build() -> void:
	UiScreen.remove_children(self)
	_buttons.clear()
	var scrim: ColorRect = ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = TacticalUiTheme.SCRIM
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scrim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel: PanelContainer = TacticalUiTheme.panel(TacticalUiTheme.PANEL_DIALOG)
	panel.custom_minimum_size = Vector2(DIALOG_WIDTH, 0.0)
	center.add_child(panel)

	var column: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_M)
	panel.add_child(column)

	var question: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_XS)
	column.add_child(question)
	question.add_child(TacticalUiTheme.paragraph(_title, TacticalUiTheme.TEXT_HEADING))
	var body_label: Label = TacticalUiTheme.paragraph(_body, TacticalUiTheme.TEXT_BODY)
	body_label.visible = _body != ""
	question.add_child(body_label)
	column.add_child(TacticalUiTheme.ornament())

	var answers: VBoxContainer = TacticalUiTheme.column(TacticalUiTheme.SPACE_S)
	column.add_child(answers)
	for choice: Dictionary in _choices:
		var btn: Button = TacticalUiTheme.button(String(choice.get("label", "")))
		btn.pressed.connect(_answer.bind(String(choice.get("id", ""))))
		answers.add_child(btn)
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
