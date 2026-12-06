# Copyright 2026
# All rights reserved.
# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

extends MovableCanvasLayer
class_name MacroBar

signal macro_triggered(macro: Dictionary)
signal edit_macros_requested()
signal macros_reordered(macros: Array)
signal loadout_selected(loadout_name: String)

const GRID_COLUMNS := 5
const GRID_ROWS := 5
const TOTAL_SLOTS := GRID_COLUMNS * GRID_ROWS
const SLOT_MIN_SIZE := Vector2(128, 34)
const MIN_SCALE := 0.45
const MAX_SCALE := 1.60


class CornerResizeGrip extends Control:
	func _ready() -> void:
		custom_minimum_size = Vector2(18, 18)
		size_flags_horizontal = Control.SIZE_SHRINK_END
		size_flags_vertical = Control.SIZE_SHRINK_END
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_FDIAGSIZE
		tooltip_text = "Drag corner to scale Macro Bar"

	func _draw() -> void:
		var col := Color(0.95, 0.80, 0.55, 0.78)
		draw_line(Vector2(6, 15), Vector2(15, 6), col, 1.5, true)
		draw_line(Vector2(10, 15), Vector2(15, 10), col, 1.5, true)
		draw_line(Vector2(14, 15), Vector2(15, 14), col, 1.5, true)


class MacroSlotButton extends Button:
	var slot_index: int = -1
	var macro_data: Dictionary = {}
	var has_macro: bool = false
	var bar: MacroBar

	func _get_drag_data(_at_position: Vector2) -> Variant:
		if not has_macro or bar == null or bar.is_locked or Global.is_moving_ui:
			return null
		var preview := Label.new()
		preview.text = text
		preview.add_theme_font_size_override("font_size", 14)
		set_drag_preview(preview)
		return {"type": "macro_slot", "from_slot": slot_index}

	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		if bar == null or bar.is_locked or Global.is_moving_ui:
			return false
		return data is Dictionary and str(data.get("type", "")) == "macro_slot"

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		if bar == null or not (data is Dictionary):
			return
		var from_slot: int = int(data.get("from_slot", -1))
		if from_slot >= 0 and from_slot != slot_index:
			bar.swap_slots(from_slot, slot_index)


var panel_container: PanelContainer
var buttons_grid: GridContainer
var loadout_select: OptionButton
var edit_button: Button
var lock_button: Button
var move_ui_bg: Panel

var is_locked := false
var _loadout_order: Array = []
var _slots: Array[MacroSlotButton] = []
var _slot_macros: Array = []
var _is_direct_dragging := false
var _drag_prev_mouse_pos := Vector2.ZERO
var _is_resizing := false
var _resize_start_mouse := Vector2.ZERO
var _resize_start_scale := 1.0
var _resize_base_size := Vector2(680, 230)


func _ready() -> void:
	layer = 10
	section_key = "macro_bar"
	_slot_macros.resize(TOTAL_SLOTS)
	for i in range(TOTAL_SLOTS):
		_slot_macros[i] = null
	_build_ui()
	GameEvents.ui_ready.connect(on_ui_ready)


func _build_ui() -> void:
	var mc := MarginContainer.new()
	mc.name = "MarginContainer"
	var default_pos: Array = DEFAULT_UI_POSITIONS["macro_bar"]
	mc.anchor_left = default_pos[0]
	mc.anchor_right = default_pos[0]
	mc.anchor_top = default_pos[1]
	mc.anchor_bottom = default_pos[1]
	mc.offset_left = 0.0
	mc.offset_top = 0.0
	mc.offset_right = 450.0
	mc.offset_bottom = 225.0
	mc.mouse_filter = Control.MOUSE_FILTER_STOP
	mc.gui_input.connect(_on_drag_gui_input)
	add_child(mc)
	margin_container = mc

	panel_container = PanelContainer.new()
	panel_container.mouse_filter = Control.MOUSE_FILTER_PASS
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.09, 0.11, 0.20, 0.80)
	panel_style.border_width_left = 2
	panel_style.border_width_top = 2
	panel_style.border_width_right = 2
	panel_style.border_width_bottom = 2
	panel_style.border_color = Color(0.907, 0.674, 0.400, 0.65)
	panel_style.corner_radius_top_left = 8
	panel_style.corner_radius_top_right = 8
	panel_style.corner_radius_bottom_right = 8
	panel_style.corner_radius_bottom_left = 8
	panel_style.content_margin_left = 8
	panel_style.content_margin_top = 6
	panel_style.content_margin_right = 14
	panel_style.content_margin_bottom = 16
	panel_container.add_theme_stylebox_override("panel", panel_style)
	mc.add_child(panel_container)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	panel_container.add_child(vbox)

	# Header bar (drag handle + Lock toggle + Edit Macros button)
	var header_panel := PanelContainer.new()
	header_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	header_panel.mouse_default_cursor_shape = Control.CURSOR_MOVE
	header_panel.tooltip_text = "Drag bar to move. Drag buttons between slots to rearrange."
	var header_style := StyleBoxFlat.new()
	header_style.bg_color = Color(0.16, 0.20, 0.34, 0.88)
	header_style.corner_radius_top_left = 5
	header_style.corner_radius_top_right = 5
	header_style.corner_radius_bottom_right = 5
	header_style.corner_radius_bottom_left = 5
	header_style.content_margin_left = 8
	header_style.content_margin_top = 3
	header_style.content_margin_right = 6
	header_style.content_margin_bottom = 3
	header_panel.add_theme_stylebox_override("panel", header_style)
	header_panel.gui_input.connect(_on_drag_gui_input)
	vbox.add_child(header_panel)

	var header_hbox := HBoxContainer.new()
	header_hbox.add_theme_constant_override("separation", 6)
	header_hbox.mouse_filter = Control.MOUSE_FILTER_PASS
	header_panel.add_child(header_hbox)

	var title_label := Label.new()
	title_label.text = "Macros (5x5)"
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_label.add_theme_font_size_override("font_size", 14)
	title_label.add_theme_color_override("font_color", Color(0.95, 0.80, 0.55, 1.0))
	header_hbox.add_child(title_label)

	loadout_select = OptionButton.new()
	loadout_select.tooltip_text = "Switch macro loadout"
	loadout_select.focus_mode = Control.FOCUS_NONE
	loadout_select.custom_minimum_size = Vector2(120, 22)
	loadout_select.add_theme_font_size_override("font_size", 12)
	loadout_select.item_selected.connect(_on_loadout_item_selected)
	header_hbox.add_child(loadout_select)

	lock_button = Button.new()
	lock_button.text = "Lock"
	lock_button.tooltip_text = "Toggle drag-to-rearrange for macro buttons"
	lock_button.focus_mode = Control.FOCUS_NONE
	lock_button.custom_minimum_size = Vector2(58, 22)
	lock_button.add_theme_font_size_override("font_size", 12)
	lock_button.pressed.connect(_on_lock_button_pressed)
	header_hbox.add_child(lock_button)

	edit_button = Button.new()
	edit_button.text = "+ Macros"
	edit_button.focus_mode = Control.FOCUS_NONE
	edit_button.custom_minimum_size = Vector2(72, 22)
	edit_button.add_theme_font_size_override("font_size", 12)
	edit_button.pressed.connect(_on_edit_button_pressed)
	header_hbox.add_child(edit_button)

	# 5x5 Macro buttons grid
	buttons_grid = GridContainer.new()
	buttons_grid.columns = GRID_COLUMNS
	buttons_grid.add_theme_constant_override("h_separation", 5)
	buttons_grid.add_theme_constant_override("v_separation", 5)
	buttons_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	vbox.add_child(buttons_grid)

	_slots.clear()
	for i in range(TOTAL_SLOTS):
		var slot_btn := MacroSlotButton.new()
		slot_btn.slot_index = i
		slot_btn.bar = self
		slot_btn.focus_mode = Control.FOCUS_NONE
		slot_btn.custom_minimum_size = SLOT_MIN_SIZE
		slot_btn.clip_text = true
		slot_btn.add_theme_font_size_override("font_size", 13)
		var idx := i
		slot_btn.pressed.connect(func() -> void: _on_slot_pressed(idx))
		buttons_grid.add_child(slot_btn)
		_slots.append(slot_btn)

	# Bottom-right corner grip for uniform scaling
	var resize_grip := CornerResizeGrip.new()
	resize_grip.gui_input.connect(_on_resize_grip_gui_input)
	mc.add_child(resize_grip)

	# Move UI overlay (for Alt Move UI mode)
	move_ui_bg = Panel.new()
	move_ui_bg.visible = false
	move_ui_bg.mouse_filter = Control.MOUSE_FILTER_PASS
	var move_style := StyleBoxFlat.new()
	move_style.bg_color = Color(0.267, 0.267, 0.267, 0.741)
	move_style.border_width_left = 2
	move_style.border_width_top = 2
	move_style.border_width_right = 2
	move_style.border_width_bottom = 2
	move_style.border_color = Color(0.780392, 0.501961, 0.360784, 1)
	move_ui_bg.add_theme_stylebox_override("panel", move_style)
	mc.add_child(move_ui_bg)

	var move_label := Label.new()
	move_label.text = "Macro Bar"
	move_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	move_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	move_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	move_label.add_theme_font_size_override("font_size", 18)
	move_label.add_theme_constant_override("outline_size", 3)
	move_label.add_theme_color_override("font_outline_color", Color(0.780392, 0.501961, 0.360784, 1))
	move_ui_bg.add_child(move_label)

	_refresh_slots()


func set_loadouts(loadout_order: Array, active_name: String) -> void:
	_loadout_order = loadout_order.duplicate(true)
	if loadout_select == null:
		return
	loadout_select.clear()
	var selected_idx := 0
	for i in range(_loadout_order.size()):
		var name_str := str(_loadout_order[i])
		loadout_select.add_item(name_str)
		if name_str == active_name:
			selected_idx = i
	if loadout_select.item_count > 0:
		loadout_select.select(selected_idx)


func _on_loadout_item_selected(index: int) -> void:
	if Global.is_moving_ui:
		return
	if index >= 0 and index < _loadout_order.size():
		loadout_selected.emit(str(_loadout_order[index]))


func set_macros(macros: Array) -> void:
	for i in range(TOTAL_SLOTS):
		_slot_macros[i] = null

	var unassigned: Array = []
	for entry in macros:
		if not (entry is Dictionary):
			continue
		var copy: Dictionary = entry.duplicate(true)
		if copy.has("slot"):
			var slot_idx := int(copy["slot"])
			if slot_idx >= 0 and slot_idx < TOTAL_SLOTS and _slot_macros[slot_idx] == null:
				_slot_macros[slot_idx] = copy
				continue
		unassigned.append(copy)

	var next_free := 0
	for copy in unassigned:
		while next_free < TOTAL_SLOTS and _slot_macros[next_free] != null:
			next_free += 1
		if next_free >= TOTAL_SLOTS:
			break
		copy["slot"] = next_free
		_slot_macros[next_free] = copy
		next_free += 1

	edit_button.text = "Edit" if not macros.is_empty() else "+ Macros"
	_refresh_slots()


func swap_slots(from_slot: int, to_slot: int) -> void:
	if from_slot < 0 or from_slot >= TOTAL_SLOTS or to_slot < 0 or to_slot >= TOTAL_SLOTS:
		return
	var tmp = _slot_macros[from_slot]
	_slot_macros[from_slot] = _slot_macros[to_slot]
	_slot_macros[to_slot] = tmp

	if _slot_macros[from_slot] is Dictionary:
		_slot_macros[from_slot]["slot"] = from_slot
	if _slot_macros[to_slot] is Dictionary:
		_slot_macros[to_slot]["slot"] = to_slot

	_refresh_slots()

	var updated_list: Array = []
	for i in range(TOTAL_SLOTS):
		if _slot_macros[i] is Dictionary:
			updated_list.append(_slot_macros[i].duplicate(true))
	macros_reordered.emit(updated_list)


func _refresh_slots() -> void:
	for i in range(TOTAL_SLOTS):
		var btn: MacroSlotButton = _slots[i]
		var entry = _slot_macros[i]
		if entry is Dictionary:
			var macro_name := str(entry.get("name", "Macro"))
			var macro_text := str(entry.get("text", ""))
			var macro_color_hex := str(entry.get("color", "#ffffff"))
			var accent_color := Color.from_string(macro_color_hex, Color.WHITE)

			btn.has_macro = true
			btn.macro_data = entry.duplicate(true)
			btn.text = macro_name
			btn.tooltip_text = macro_text if is_locked else "%s\n(Drag to rearrange)" % macro_text

			var normal_style := StyleBoxFlat.new()
			normal_style.bg_color = Color(0.16, 0.20, 0.34, 0.92)
			normal_style.border_width_left = 2
			normal_style.border_width_top = 2
			normal_style.border_width_right = 2
			normal_style.border_width_bottom = 2
			normal_style.border_color = Color(accent_color.r, accent_color.g, accent_color.b, 0.85)
			normal_style.corner_radius_top_left = 5
			normal_style.corner_radius_top_right = 5
			normal_style.corner_radius_bottom_right = 5
			normal_style.corner_radius_bottom_left = 5
			normal_style.content_margin_left = 6
			normal_style.content_margin_right = 6
			normal_style.content_margin_top = 4
			normal_style.content_margin_bottom = 4

			var hover_style := normal_style.duplicate()
			hover_style.bg_color = Color(0.24, 0.30, 0.48, 0.96)

			var pressed_style := normal_style.duplicate()
			pressed_style.bg_color = Color(0.11, 0.14, 0.25, 0.98)

			btn.add_theme_stylebox_override("normal", normal_style)
			btn.add_theme_stylebox_override("hover", hover_style)
			btn.add_theme_stylebox_override("pressed", pressed_style)
			btn.add_theme_color_override("font_color", accent_color)
			btn.add_theme_color_override("font_hover_color", accent_color)
			btn.add_theme_color_override("font_pressed_color", accent_color)
		else:
			btn.has_macro = false
			btn.macro_data = {}
			btn.text = ""
			btn.tooltip_text = "" if is_locked else "Empty slot (drop macro here)"

			var empty_style := StyleBoxFlat.new()
			empty_style.bg_color = Color(0.12, 0.14, 0.24, 0.25 if is_locked else 0.45)
			empty_style.border_width_left = 1
			empty_style.border_width_top = 1
			empty_style.border_width_right = 1
			empty_style.border_width_bottom = 1
			empty_style.border_color = Color(0.45, 0.50, 0.65, 0.18 if is_locked else 0.38)
			empty_style.corner_radius_top_left = 5
			empty_style.corner_radius_top_right = 5
			empty_style.corner_radius_bottom_right = 5
			empty_style.corner_radius_bottom_left = 5

			btn.add_theme_stylebox_override("normal", empty_style)
			btn.add_theme_stylebox_override("hover", empty_style)
			btn.add_theme_stylebox_override("pressed", empty_style)

	if margin_container:
		margin_container.size = Vector2.ZERO


func _on_slot_pressed(slot_index: int) -> void:
	if Global.is_moving_ui:
		return
	var entry = _slot_macros[slot_index]
	if entry is Dictionary:
		macro_triggered.emit(entry.duplicate(true))


func _on_lock_button_pressed() -> void:
	if Global.is_moving_ui:
		return
	is_locked = not is_locked
	lock_button.text = "Unlock" if is_locked else "Lock"
	_refresh_slots()


func _on_edit_button_pressed() -> void:
	if Global.is_moving_ui:
		return
	edit_macros_requested.emit()


func _on_drag_gui_input(event: InputEvent) -> void:
	if Global.is_moving_ui:
		if event is InputEventMouseButton:
			on_container_mouse_button_event(event)
		return

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_is_direct_dragging = true
				_drag_prev_mouse_pos = get_viewport().get_mouse_position()
			else:
				if _is_direct_dragging:
					_is_direct_dragging = false
					save_position()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _is_direct_dragging:
		var current_pos := get_viewport().get_mouse_position()
		var delta := current_pos - _drag_prev_mouse_pos
		_drag_prev_mouse_pos = current_pos
		var window_size := Vector2(get_window().get_size())
		if window_size.x > 0.0 and window_size.y > 0.0:
			var new_x := clampf(margin_container.anchor_left + (delta.x / window_size.x), 0.0, 0.92)
			var new_y := clampf(margin_container.anchor_top + (delta.y / window_size.y), 0.0, 0.92)
			set_anchor_position([new_x, new_y])
		get_viewport().set_input_as_handled()


func _on_resize_grip_gui_input(event: InputEvent) -> void:
	if Global.is_moving_ui:
		if event is InputEventMouseButton:
			on_container_mouse_button_event(event)
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_is_resizing = true
			_resize_start_mouse = get_viewport().get_mouse_position()
			_resize_start_scale = margin_container.scale.x
			_resize_base_size = margin_container.size
			if _resize_base_size.length() < 10.0:
				_resize_base_size = Vector2(680, 230)
		else:
			if _is_resizing:
				_is_resizing = false
				save_scale()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _is_resizing:
		var delta := get_viewport().get_mouse_position() - _resize_start_mouse
		var base_len := maxf(_resize_base_size.length(), 100.0)
		var diag_dir := _resize_base_size.normalized()
		var delta_scale := delta.dot(diag_dir) / base_len
		var new_scale := clampf(_resize_start_scale + delta_scale, MIN_SCALE, MAX_SCALE)
		margin_container.scale = Vector2(new_scale, new_scale)
		get_viewport().set_input_as_handled()


func on_move_ui_on() -> void:
	_is_direct_dragging = false
	_is_resizing = false
	move_ui_bg.show()


func on_move_ui_off() -> void:
	move_ui_bg.hide()
