# Copyright 2026
# All rights reserved.
# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

extends CanvasLayer
class_name MacroEditor

signal macros_updated(macros: Array)

const COLOR_PRESETS := [
	{"label": "White", "hex": "#ffffff"},
	{"label": "Yellow", "hex": "#ffe066"},
	{"label": "Cyan", "hex": "#66e0ff"},
	{"label": "Orange", "hex": "#ff9f43"},
	{"label": "Red", "hex": "#ff6b6b"},
	{"label": "Green", "hex": "#6bff8b"},
	{"label": "Magenta", "hex": "#e080ff"}
]

const LPDU_PRESETS := [
	# Top-left: Personal spread & Acc.Bomb macros
	{"name": "Short Spread", "text": "I'm SHORT SPREAD", "color": "#e080ff", "clear_first": false, "slot": 0, "marker": "short_spread"},
	{"name": "Long Spread", "text": "I'm LONG SPREAD", "color": "#ff6b6b", "clear_first": false, "slot": 1, "marker": "long_spread"},
	{"name": "Fake Bomb", "text": "Bomb: MOTION", "color": "#ffe066", "clear_first": false, "slot": 5},
	{"name": "Real Bomb", "text": "Bomb: STILLNESS", "color": "#ffe066", "clear_first": false, "slot": 6},
	# Top-right: Shotcaller Gaze macros
	{"name": "Fake Gaze 1", "text": "Gaze1: Look INSIDE.", "color": "#ff6b6b", "clear_first": false, "slot": 3},
	{"name": "Real Gaze 1", "text": "Gaze1: Look OUT.", "color": "#6bff8b", "clear_first": false, "slot": 4},
	{"name": "Fake Gaze 2", "text": "Gaze2: Look INSIDE.", "color": "#ff6b6b", "clear_first": false, "slot": 8},
	{"name": "Real Gaze 2", "text": "Gaze2: Look OUT.", "color": "#6bff8b", "clear_first": false, "slot": 9},
	# Bottom-left: Shotcaller AoE (Lightning / Ice) macros
	{"name": "True Lightning", "text": "TRUE lightning (Lines)", "color": "#e080ff", "clear_first": false, "slot": 15},
	{"name": "Fake Lightning", "text": "FAKE lightning (Lines)", "color": "#e080ff", "clear_first": false, "slot": 16},
	{"name": "True Ice", "text": "TRUE ice (Cones)", "color": "#66e0ff", "clear_first": false, "slot": 20},
	{"name": "Fake Ice", "text": "FAKE ice (Cones)", "color": "#66e0ff", "clear_first": false, "slot": 21},
	# Bottom-right: Shotcaller Chaos (Inferno / Tsunami) macros
	{"name": "Real Inferno", "text": "Fire is AOE (dodge)", "color": "#ff9f43", "clear_first": false, "slot": 18},
	{"name": "Fake Inferno", "text": "Fire is DONUT (stay)", "color": "#ff9f43", "clear_first": false, "slot": 19},
	{"name": "Real Tsunami", "text": "Water is DONUT (stay)", "color": "#66e0ff", "clear_first": false, "slot": 23},
	{"name": "Fake Tsunami", "text": "Water is AOE (dodge)", "color": "#66e0ff", "clear_first": false, "slot": 24}
]

var _macros: Array = []
var _editing_index := -1

var name_input: LineEdit
var text_input: TextEdit
var color_select: OptionButton
var clear_first_checkbox: CheckBox
var save_button: Button
var cancel_edit_button: Button
var error_label: Label
var list_vbox: VBoxContainer


func _ready() -> void:
	layer = 20
	visible = false
	_build_ui()


func _exit_tree() -> void:
	if visible:
		Global.is_editing_macros = false


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close_editor()
		get_viewport().set_input_as_handled()


func open_editor(current_macros: Array) -> void:
	_macros = current_macros.duplicate(true)
	_reset_form()
	_refresh_list()
	visible = true
	Global.is_editing_macros = true


func close_editor() -> void:
	visible = false
	Global.is_editing_macros = false
	_reset_form()


func _build_ui() -> void:
	# Dimmed full-screen backdrop that blocks clicks to the 3D scene
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.0, 0.0, 0.0, 0.45)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	backdrop.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 540)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.132, 0.159, 0.306, 0.96)
	panel_style.border_width_left = 2
	panel_style.border_width_top = 2
	panel_style.border_width_right = 2
	panel_style.border_width_bottom = 2
	panel_style.border_color = Color(0.907, 0.674, 0.400, 1.0)
	panel_style.corner_radius_top_left = 16
	panel_style.corner_radius_top_right = 16
	panel_style.corner_radius_bottom_right = 16
	panel_style.corner_radius_bottom_left = 16
	panel_style.content_margin_left = 22
	panel_style.content_margin_top = 18
	panel_style.content_margin_right = 22
	panel_style.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 12)
	panel.add_child(root_vbox)

	# Title
	var title := Label.new()
	title.text = "User Macros"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_constant_override("outline_size", 3)
	title.add_theme_color_override("font_outline_color", Color(1.0, 0.604, 0.176, 1.0))
	root_vbox.add_child(title)

	# Form: Button Label
	var name_hbox := HBoxContainer.new()
	name_hbox.add_theme_constant_override("separation", 10)
	root_vbox.add_child(name_hbox)

	var name_label := Label.new()
	name_label.text = "Button Label:"
	name_label.custom_minimum_size = Vector2(115, 0)
	name_label.add_theme_font_size_override("font_size", 15)
	name_hbox.add_child(name_label)

	name_input = LineEdit.new()
	name_input.placeholder_text = "e.g. Short Bomb"
	name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_input.add_theme_font_size_override("font_size", 15)
	name_hbox.add_child(name_input)

	# Form: Text to Print
	var text_label := Label.new()
	text_label.text = "Text to Print:"
	text_label.add_theme_font_size_override("font_size", 15)
	root_vbox.add_child(text_label)

	text_input = TextEdit.new()
	text_input.placeholder_text = "Text that stays on screen when this button is pressed..."
	text_input.custom_minimum_size = Vector2(0, 68)
	text_input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	text_input.add_theme_font_size_override("font_size", 14)
	root_vbox.add_child(text_input)

	# Form: Color & Clear-first options
	var opts_hbox := HBoxContainer.new()
	opts_hbox.add_theme_constant_override("separation", 14)
	root_vbox.add_child(opts_hbox)

	var color_label := Label.new()
	color_label.text = "Text Color:"
	color_label.add_theme_font_size_override("font_size", 14)
	opts_hbox.add_child(color_label)

	color_select = OptionButton.new()
	color_select.custom_minimum_size = Vector2(120, 0)
	color_select.focus_mode = Control.FOCUS_NONE
	for preset in COLOR_PRESETS:
		color_select.add_item(preset["label"])
	opts_hbox.add_child(color_select)

	clear_first_checkbox = CheckBox.new()
	clear_first_checkbox.text = "Clear previous text on press"
	clear_first_checkbox.focus_mode = Control.FOCUS_NONE
	clear_first_checkbox.add_theme_font_size_override("font_size", 14)
	opts_hbox.add_child(clear_first_checkbox)

	# Form action buttons
	var form_btn_hbox := HBoxContainer.new()
	form_btn_hbox.add_theme_constant_override("separation", 10)
	root_vbox.add_child(form_btn_hbox)

	save_button = Button.new()
	save_button.text = "Add Macro"
	save_button.focus_mode = Control.FOCUS_NONE
	save_button.custom_minimum_size = Vector2(120, 32)
	save_button.pressed.connect(_on_save_button_pressed)
	form_btn_hbox.add_child(save_button)

	cancel_edit_button = Button.new()
	cancel_edit_button.text = "Cancel Edit"
	cancel_edit_button.focus_mode = Control.FOCUS_NONE
	cancel_edit_button.visible = false
	cancel_edit_button.pressed.connect(_reset_form)
	form_btn_hbox.add_child(cancel_edit_button)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form_btn_hbox.add_child(spacer)

	var presets_btn := Button.new()
	presets_btn.text = "Load LPDU Preset"
	presets_btn.focus_mode = Control.FOCUS_NONE
	presets_btn.tooltip_text = "Replace macro grid with the LPDU Phase 4 preset"
	presets_btn.pressed.connect(_on_load_preset_pressed)
	form_btn_hbox.add_child(presets_btn)

	error_label = Label.new()
	error_label.visible = false
	error_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.45, 1.0))
	error_label.add_theme_font_size_override("font_size", 13)
	root_vbox.add_child(error_label)

	var sep := HSeparator.new()
	root_vbox.add_child(sep)

	var list_header := Label.new()
	list_header.text = "Saved Macro Buttons:"
	list_header.add_theme_font_size_override("font_size", 15)
	root_vbox.add_child(list_header)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 175)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(scroll)

	list_vbox = VBoxContainer.new()
	list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(list_vbox)

	# Bottom bar
	var bottom_hbox := HBoxContainer.new()
	bottom_hbox.add_theme_constant_override("separation", 10)
	root_vbox.add_child(bottom_hbox)

	var clear_all_btn := Button.new()
	clear_all_btn.text = "Clear All"
	clear_all_btn.focus_mode = Control.FOCUS_NONE
	clear_all_btn.pressed.connect(_on_clear_all_pressed)
	bottom_hbox.add_child(clear_all_btn)

	var bottom_spacer := Control.new()
	bottom_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_hbox.add_child(bottom_spacer)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.custom_minimum_size = Vector2(100, 34)
	close_btn.pressed.connect(close_editor)
	bottom_hbox.add_child(close_btn)


func _reset_form() -> void:
	_editing_index = -1
	if name_input:
		name_input.text = ""
	if text_input:
		text_input.text = ""
	if color_select:
		color_select.select(0)
	if clear_first_checkbox:
		clear_first_checkbox.button_pressed = false
	if save_button:
		save_button.text = "Add Macro"
	if cancel_edit_button:
		cancel_edit_button.visible = false
	if error_label:
		error_label.visible = false


func _refresh_list() -> void:
	for child in list_vbox.get_children():
		child.queue_free()

	if _macros.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No macros defined yet. Add one above or load P4 presets."
		empty_lbl.add_theme_color_override("font_color", Color(0.75, 0.78, 0.85, 0.75))
		empty_lbl.add_theme_font_size_override("font_size", 14)
		list_vbox.add_child(empty_lbl)
		return

	for i in range(_macros.size()):
		var entry: Dictionary = _macros[i]
		var row_panel := PanelContainer.new()
		var row_style := StyleBoxFlat.new()
		row_style.bg_color = Color(0.10, 0.12, 0.23, 0.85)
		row_style.corner_radius_top_left = 6
		row_style.corner_radius_top_right = 6
		row_style.corner_radius_bottom_right = 6
		row_style.corner_radius_bottom_left = 6
		row_style.content_margin_left = 8
		row_style.content_margin_top = 4
		row_style.content_margin_right = 8
		row_style.content_margin_bottom = 4
		row_panel.add_theme_stylebox_override("panel", row_style)
		list_vbox.add_child(row_panel)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row_panel.add_child(row)

		var macro_name := str(entry.get("name", "Macro"))
		var macro_text := str(entry.get("text", "")).replace("\n", " / ")
		var macro_color := Color.from_string(str(entry.get("color", "#ffffff")), Color.WHITE)

		var info_lbl := Label.new()
		info_lbl.text = "[%s]  %s" % [macro_name, macro_text]
		info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		info_lbl.add_theme_color_override("font_color", macro_color)
		info_lbl.add_theme_font_size_override("font_size", 14)
		row.add_child(info_lbl)

		var up_btn := Button.new()
		up_btn.text = "Up"
		up_btn.focus_mode = Control.FOCUS_NONE
		up_btn.disabled = (i == 0)
		var idx := i
		up_btn.pressed.connect(func() -> void: _move_macro(idx, -1))
		row.add_child(up_btn)

		var down_btn := Button.new()
		down_btn.text = "Down"
		down_btn.focus_mode = Control.FOCUS_NONE
		down_btn.disabled = (i == _macros.size() - 1)
		down_btn.pressed.connect(func() -> void: _move_macro(idx, 1))
		row.add_child(down_btn)

		var edit_btn := Button.new()
		edit_btn.text = "Edit"
		edit_btn.focus_mode = Control.FOCUS_NONE
		edit_btn.pressed.connect(func() -> void: _start_edit_macro(idx))
		row.add_child(edit_btn)

		var del_btn := Button.new()
		del_btn.text = "Delete"
		del_btn.focus_mode = Control.FOCUS_NONE
		del_btn.pressed.connect(func() -> void: _delete_macro(idx))
		row.add_child(del_btn)


func _on_save_button_pressed() -> void:
	var label_str := name_input.text.strip_edges()
	var body_str := text_input.text.strip_edges()
	if label_str.is_empty():
		_show_error("Please enter a button label.")
		return
	if body_str.is_empty():
		_show_error("Please enter the text to print when the button is pressed.")
		return

	var color_idx := clampi(color_select.selected, 0, COLOR_PRESETS.size() - 1)
	var new_entry := {
		"name": label_str,
		"text": body_str,
		"color": COLOR_PRESETS[color_idx]["hex"],
		"clear_first": clear_first_checkbox.button_pressed
	}

	if _editing_index >= 0 and _editing_index < _macros.size():
		if _macros[_editing_index] is Dictionary:
			if _macros[_editing_index].has("slot"):
				new_entry["slot"] = int(_macros[_editing_index]["slot"])
			if _macros[_editing_index].has("marker"):
				new_entry["marker"] = str(_macros[_editing_index]["marker"])
		_macros[_editing_index] = new_entry
	else:
		var free_slot := _find_first_free_slot()
		if free_slot == -1:
			_show_error("All 25 macro slots (5x5 grid) are full.")
			return
		new_entry["slot"] = free_slot
		_macros.append(new_entry)

	_reset_form()
	_commit_changes()


func _start_edit_macro(index: int) -> void:
	if index < 0 or index >= _macros.size():
		return
	_editing_index = index
	var entry: Dictionary = _macros[index]
	name_input.text = str(entry.get("name", ""))
	text_input.text = str(entry.get("text", ""))
	clear_first_checkbox.button_pressed = bool(entry.get("clear_first", false))

	var hex := str(entry.get("color", "#ffffff")).to_lower()
	var matched_idx := 0
	for i in range(COLOR_PRESETS.size()):
		if COLOR_PRESETS[i]["hex"] == hex:
			matched_idx = i
			break
	color_select.select(matched_idx)

	save_button.text = "Update Macro"
	cancel_edit_button.visible = true
	error_label.visible = false


func _move_macro(index: int, direction: int) -> void:
	var target := index + direction
	if target < 0 or target >= _macros.size():
		return
	var tmp = _macros[index]
	_macros[index] = _macros[target]
	_macros[target] = tmp
	if _macros[index] is Dictionary and _macros[target] is Dictionary:
		if _macros[index].has("slot") and _macros[target].has("slot"):
			var slot_tmp := int(_macros[index]["slot"])
			_macros[index]["slot"] = int(_macros[target]["slot"])
			_macros[target]["slot"] = slot_tmp
	if _editing_index == index:
		_editing_index = target
	elif _editing_index == target:
		_editing_index = index
	_commit_changes()


func _delete_macro(index: int) -> void:
	if index < 0 or index >= _macros.size():
		return
	_macros.remove_at(index)
	if _editing_index == index:
		_reset_form()
	elif _editing_index > index:
		_editing_index -= 1
	_commit_changes()


func _on_load_preset_pressed() -> void:
	_macros.clear()
	_reset_form()
	var used_slots := {}
	for preset in LPDU_PRESETS:
		var target_slot := -1
		if preset.has("slot") and not used_slots.has(int(preset["slot"])):
			target_slot = int(preset["slot"])
		else:
			target_slot = _find_first_free_slot()
		if target_slot == -1:
			break
		var entry_copy: Dictionary = preset.duplicate(true)
		entry_copy["slot"] = target_slot
		used_slots[target_slot] = true
		_macros.append(entry_copy)
	_commit_changes()


func _find_first_free_slot() -> int:
	var used := {}
	for entry in _macros:
		if entry is Dictionary and entry.has("slot"):
			used[int(entry["slot"])] = true
	for i in range(MacroBar.TOTAL_SLOTS):
		if not used.has(i):
			return i
	return -1


func _on_clear_all_pressed() -> void:
	_macros.clear()
	_reset_form()
	_commit_changes()


func _show_error(msg: String) -> void:
	error_label.text = msg
	error_label.visible = true


func _commit_changes() -> void:
	_refresh_list()
	macros_updated.emit(_macros.duplicate(true))
