class_name RowScroll
extends ScrollContainer
## A vertical list that only ever shows whole rows. A row that the upper or lower edge would
## cut is hidden and takes no clicks until it fits; the wheel moves from row to row. A row that
## is higher than the list stays visible, or it could not be read at all.

## Set on a container inside the list whose children are the rows, instead of itself.
const META_ROW_LIST: StringName = &"row_list"
## Rounding in the layout must not hide a row that fits exactly.
const TOLERANCE: float = 0.75

var _is_update_queued: bool = false
var _is_focus_checked: bool = true


func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS
	get_v_scroll_bar().value_changed.connect(func(_value: float) -> void: update_rows())
	resized.connect(_on_layout_changed)
	sort_children.connect(_queue_update)
	child_entered_tree.connect(_on_content_added)


## Marks a container inside the list: its children count as rows of the list.
static func mark_rows(container: Control) -> void:
	container.set_meta(META_ROW_LIST, true)


## The visible rows from top to bottom.
func get_rows() -> Array[Control]:
	var rows: Array[Control] = []
	for child: Node in get_children():
		_collect_rows(child, rows, 0)
	return rows


func is_row_shown(row: Control) -> bool:
	return row.is_visible_in_tree() and row.modulate.a > 0.0


## Shows each row that is wholly inside the list, and only those.
func update_rows() -> void:
	_is_update_queued = false
	if not is_inside_tree() or size.y <= 0.0:
		return
	if not _is_focus_checked:
		_is_focus_checked = true
		var focused: Control = get_viewport().gui_get_focus_owner()
		if focused != null and is_ancestor_of(focused):
			show_row_of(focused)
	for row: Control in get_rows():
		var top: float = _top_of(row)
		var is_inside: bool = top >= -TOLERANCE and top + row.size.y <= size.y + TOLERANCE
		var is_shown: bool = is_inside or row.size.y > size.y + TOLERANCE
		row.modulate.a = 1.0 if is_shown else 0.0
		row.mouse_behavior_recursive = (
			Control.MOUSE_BEHAVIOR_INHERITED if is_shown else Control.MOUSE_BEHAVIOR_DISABLED
		)


## Scrolls until the whole row that holds a control can be seen.
func show_row_of(ctrl: Control) -> void:
	if ctrl == null or not is_ancestor_of(ctrl):
		return
	for row: Control in get_rows():
		if row == ctrl or row.is_ancestor_of(ctrl):
			ensure_control_visible(row)
			update_rows()
			return
	ensure_control_visible(ctrl)


func _gui_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button == null or not button.pressed:
		return
	var step: int = 0
	if button.button_index == MOUSE_BUTTON_WHEEL_UP:
		step = -1
	elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		step = 1
	if step == 0 or not get_v_scroll_bar().visible:
		return
	scroll_rows(step)
	accept_event()


## Moves the list by a number of rows, so that a row starts at the upper edge.
func scroll_rows(step: int) -> void:
	var rows: Array[Control] = get_rows()
	var target: float = -1.0
	if step > 0:
		for row: Control in rows:
			if _top_of(row) > TOLERANCE:
				target = _top_of(row)
				break
	else:
		for row: Control in rows:
			if _top_of(row) < -TOLERANCE:
				target = _top_of(row)
	if step > 0 and target > 0.0 or step < 0 and target < 0.0:
		# A row higher than the list is passed in smaller steps.
		target = clampf(target, -size.y * 0.75, size.y * 0.75)
		scroll_vertical = roundi(float(scroll_vertical) + target)
	update_rows()


func _collect_rows(node: Node, rows: Array[Control], depth: int) -> void:
	var ctrl: Control = node as Control
	if ctrl == null or ctrl is ScrollBar or not ctrl.visible:
		return
	if depth < 2 and ctrl is Container and not ctrl.has_meta(META_ROW_LIST) and _is_wrapper(ctrl, depth):
		for child: Node in ctrl.get_children():
			_collect_rows(child, rows, depth + 1)
	elif ctrl.has_meta(META_ROW_LIST):
		for child: Node in ctrl.get_children():
			var row: Control = child as Control
			if row != null and row.has_meta(META_ROW_LIST):
				_collect_rows(row, rows, depth + 1)
			elif row != null and row.visible:
				rows.append(row)
	else:
		rows.append(ctrl)


## The list's own padding and column are no rows.
static func _is_wrapper(ctrl: Control, depth: int) -> bool:
	return depth == 0 or ctrl.get_parent() is MarginContainer


func _top_of(row: Control) -> float:
	return row.get_global_rect().position.y / maxf(0.0001, get_global_transform().get_scale().y) - (
		get_global_rect().position.y / maxf(0.0001, get_global_transform().get_scale().y)
	)


func _on_content_added(node: Node) -> void:
	var content: Control = node as Control
	if content != null and not content is ScrollBar:
		content.resized.connect(_on_layout_changed)
		content.minimum_size_changed.connect(_queue_update)


## A row that got the focus before the list had its size is brought into view now.
func _on_layout_changed() -> void:
	_is_focus_checked = false
	_queue_update()


func _queue_update() -> void:
	if _is_update_queued:
		return
	_is_update_queued = true
	update_rows.call_deferred()
