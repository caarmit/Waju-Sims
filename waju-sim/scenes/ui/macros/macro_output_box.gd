# Copyright 2026
# All rights reserved.
# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

extends MovableCanvasLayer
class_name MacroOutputBox

const DEFAULT_BOX_SIZE := Vector2(360, 280)
const MIN_BOX_SIZE := Vector2(220, 110)
const MAX_BOX_SIZE := Vector2(900, 720)
const DEFAULT_FONT_SIZE := 20
const MIN_FONT_SIZE := 12
const MAX_FONT_SIZE := 36
const FONT_SIZE_STEP := 2
const PLACEHOLDER_TEXT := "Drag to move. Press a macro button to print here."


class CornerResizeGrip extends Control:
	func _ready() -> void:
		custom_minimum_size = Vector2(18, 18)
		size_flags_horizontal = Control.SIZE_SHRINK_END
		size_flags_vertical = Control.SIZE_SHRINK_END
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_FDIAGSIZE
		tooltip_text = "Drag corner to resize Macro Output"

	func _draw() -> void:
		var col := Color(0.95, 0.80, 0.55, 0.78)
		draw_line(Vector2(6, 15), Vector2(15, 6), col, 1.5, true)
		draw_line(Vector2(10, 15), Vector2(15, 10), col, 1.5, true)
		draw_line(Vector2(14, 15), Vector2(15, 14), col, 1.5, true)


var panel_container: PanelContainer
var header_panel: PanelContainer
var output_label: RichTextLabel
var font_dec_button: Button
var font_inc_button: Button
var clear_button: Button
var move_ui_bg: Panel

var _box_size := DEFAULT_BOX_SIZE
var _font_size := DEFAULT_FONT_SIZE
var _is_direct_dragging := false
var _drag_prev_mouse_pos := Vector2.ZERO
var _is_resizing := false
var _resize_start_mouse := Vector2.ZERO
var _resize_start_size := DEFAULT_BOX_SIZE
var _has_entries := false


func _ready() -> void:
	layer = 10
	section_key = "macro_output"
	_build_ui()
	GameEvents.ui_ready.connect(on_ui_ready)


func _build_ui() -> void:
	var mc := MarginContainer.new()
	mc.name = "MarginContainer"
	var default_pos: Array = DEFAULT_UI_POSITIONS["macro_output"]
	mc.anchor_left = default_pos[0]
	mc.anchor_right = default_pos[0]
	mc.anchor_top = default_pos[1]
	mc.anchor_bottom = default_pos[1]
	mc.offset_left = 0.0
	mc.offset_top = 0.0
	mc.offset_right = _box_size.x
	mc.offset_bottom = _box_size.y
	mc.custom_minimum_size = _box_size
	mc.mouse_filter = Control.MOUSE_FILTER_STOP
	mc.gui_input.connect(_on_drag_gui_input)
	add_child(mc)
	margin_container = mc

	panel_container = PanelContainer.new()
	panel_container.custom_minimum_size = _box_size
	panel_container.mouse_filter = Control.MOUSE_FILTER_PASS
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.09, 0.11, 0.20, 0.84)
	panel_style.border_width_left = 2
	panel_style.border_width_top = 2
	panel_style.border_width_right = 2
	panel_style.border_width_bottom = 2
	panel_style.border_color = Color(0.907, 0.674, 0.400, 0.75)
	panel_style.corner_radius_top_left = 8
	panel_style.corner_radius_top_right = 8
	panel_style.corner_radius_bottom_right = 8
	panel_style.corner_radius_bottom_left = 8
	panel_style.content_margin_left = 8
	panel_style.content_margin_top = 6
	panel_style.content_margin_right = 8
	panel_style.content_margin_bottom = 14
	panel_container.add_theme_stylebox_override("panel", panel_style)
	mc.add_child(panel_container)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	panel_container.add_child(vbox)

	# Header bar (direct drag handle + Font size buttons + Clear button)
	header_panel = PanelContainer.new()
	header_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	header_panel.mouse_default_cursor_shape = Control.CURSOR_MOVE
	header_panel.tooltip_text = "Drag to move Macro Output"
	var header_style := StyleBoxFlat.new()
	header_style.bg_color = Color(0.16, 0.20, 0.34, 0.90)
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
	header_hbox.add_theme_constant_override("separation", 5)
	header_hbox.mouse_filter = Control.MOUSE_FILTER_PASS
	header_panel.add_child(header_hbox)

	var title_label := Label.new()
	title_label.text = "Macro Output"
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_label.add_theme_font_size_override("font_size", 14)
	title_label.add_theme_color_override("font_color", Color(0.95, 0.80, 0.55, 1.0))
	header_hbox.add_child(title_label)

	font_dec_button = Button.new()
	font_dec_button.text = "A-"
	font_dec_button.tooltip_text = "Decrease text size"
	font_dec_button.focus_mode = Control.FOCUS_NONE
	font_dec_button.custom_minimum_size = Vector2(30, 22)
	font_dec_button.add_theme_font_size_override("font_size", 12)
	font_dec_button.pressed.connect(_on_font_dec_pressed)
	header_hbox.add_child(font_dec_button)

	font_inc_button = Button.new()
	font_inc_button.text = "A+"
	font_inc_button.tooltip_text = "Increase text size"
	font_inc_button.focus_mode = Control.FOCUS_NONE
	font_inc_button.custom_minimum_size = Vector2(30, 22)
	font_inc_button.add_theme_font_size_override("font_size", 12)
	font_inc_button.pressed.connect(_on_font_inc_pressed)
	header_hbox.add_child(font_inc_button)

	clear_button = Button.new()
	clear_button.text = "Clear"
	clear_button.focus_mode = Control.FOCUS_NONE
	clear_button.custom_minimum_size = Vector2(50, 22)
	clear_button.add_theme_font_size_override("font_size", 12)
	clear_button.pressed.connect(clear_output)
	header_hbox.add_child(clear_button)

	# Scrollable text output area
	output_label = RichTextLabel.new()
	output_label.bbcode_enabled = false
	output_label.scroll_following = true
	output_label.fit_content = false
	output_label.selection_enabled = false
	output_label.custom_minimum_size = Vector2(_box_size.x - 20.0, _box_size.y - 54.0)
	output_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	output_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	output_label.mouse_filter = Control.MOUSE_FILTER_PASS
	output_label.mouse_default_cursor_shape = Control.CURSOR_MOVE
	output_label.add_theme_font_size_override("normal_font_size", _font_size)
	output_label.add_theme_constant_override("outline_size", 2)
	output_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	vbox.add_child(output_label)

	# Bottom-right corner grip for resizing width/height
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
	move_label.text = "Macro Output"
	move_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	move_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	move_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	move_label.add_theme_font_size_override("font_size", 18)
	move_label.add_theme_constant_override("outline_size", 3)
	move_label.add_theme_color_override("font_outline_color", Color(0.780392, 0.501961, 0.360784, 1))
	move_ui_bg.add_child(move_label)

	_show_placeholder()


func load_position_and_scale():
	super.load_position_and_scale()
	if SavedVariables.has_data("macros", "output_size"):
		var saved_size = SavedVariables.get_data("macros", "output_size")
		if saved_size is Vector2:
			_apply_box_size(Vector2(
				clampf(saved_size.x, MIN_BOX_SIZE.x, MAX_BOX_SIZE.x),
				clampf(saved_size.y, MIN_BOX_SIZE.y, MAX_BOX_SIZE.y)
			))
	if SavedVariables.has_data("macros", "output_font_size"):
		var saved_font := int(SavedVariables.get_data("macros", "output_font_size"))
		_apply_font_size(clampi(saved_font, MIN_FONT_SIZE, MAX_FONT_SIZE))


func reset_position():
	_apply_box_size(DEFAULT_BOX_SIZE)
	_apply_font_size(DEFAULT_FONT_SIZE)
	GameEvents.emit_variable_saved("macros", "output_size", _box_size)
	GameEvents.emit_variable_saved("macros", "output_font_size", _font_size)
	super.reset_position()


func _apply_box_size(new_size: Vector2) -> void:
	_box_size = new_size
	if panel_container:
		panel_container.custom_minimum_size = _box_size
	if output_label:
		output_label.custom_minimum_size = Vector2(
			maxf(_box_size.x - 20.0, 120.0),
			maxf(_box_size.y - 54.0, 50.0)
		)
	if margin_container:
		margin_container.custom_minimum_size = _box_size
		margin_container.offset_right = margin_container.offset_left + _box_size.x
		margin_container.offset_bottom = margin_container.offset_top + _box_size.y
		margin_container.size = _box_size


func _apply_font_size(new_size: int) -> void:
	_font_size = clampi(new_size, MIN_FONT_SIZE, MAX_FONT_SIZE)
	if output_label:
		output_label.add_theme_font_size_override("normal_font_size", _font_size)


func _on_font_dec_pressed() -> void:
	if Global.is_moving_ui:
		return
	_apply_font_size(_font_size - FONT_SIZE_STEP)
	GameEvents.emit_variable_saved("macros", "output_font_size", _font_size)


func _on_font_inc_pressed() -> void:
	if Global.is_moving_ui:
		return
	_apply_font_size(_font_size + FONT_SIZE_STEP)
	GameEvents.emit_variable_saved("macros", "output_font_size", _font_size)


func _show_placeholder() -> void:
	output_label.clear()
	output_label.push_color(Color(0.65, 0.70, 0.80, 0.65))
	output_label.add_text(PLACEHOLDER_TEXT)
	output_label.pop()
	_has_entries = false


func append_macro_text(text: String, color_hex: String = "#ffffff", clear_first: bool = false) -> void:
	if text.is_empty():
		return
	if clear_first or not _has_entries:
		output_label.clear()
		_has_entries = false

	if _has_entries:
		output_label.add_text("\n")

	var color := Color.from_string(color_hex, Color.WHITE)
	output_label.push_color(color)
	output_label.add_text(text)
	output_label.pop()
	_has_entries = true
	visible = true


func clear_output() -> void:
	_show_placeholder()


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
			_resize_start_size = _box_size
		else:
			if _is_resizing:
				_is_resizing = false
				GameEvents.emit_variable_saved("macros", "output_size", _box_size)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _is_resizing:
		var scale_factor := maxf(margin_container.scale.x, 0.1)
		var delta := (get_viewport().get_mouse_position() - _resize_start_mouse) / scale_factor
		var new_size := Vector2(
			clampf(_resize_start_size.x + delta.x, MIN_BOX_SIZE.x, MAX_BOX_SIZE.x),
			clampf(_resize_start_size.y + delta.y, MIN_BOX_SIZE.y, MAX_BOX_SIZE.y)
		)
		_apply_box_size(new_size)
		get_viewport().set_input_as_handled()


func on_move_ui_on() -> void:
	_is_direct_dragging = false
	_is_resizing = false
	move_ui_bg.show()


func on_move_ui_off() -> void:
	move_ui_bg.hide()
