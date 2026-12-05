# Copyright 2026
# All rights reserved.
# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

extends MovableCanvasLayer
class_name MacroOutputBox

const BOX_MIN_SIZE := Vector2(440, 240)
const PLACEHOLDER_TEXT := "Drag to move. Press a macro button to print here."

var panel_container: PanelContainer
var header_panel: PanelContainer
var output_label: RichTextLabel
var clear_button: Button
var move_ui_bg: Panel

var _is_direct_dragging := false
var _drag_prev_mouse_pos := Vector2.ZERO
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
	mc.offset_right = BOX_MIN_SIZE.x
	mc.offset_bottom = BOX_MIN_SIZE.y
	mc.custom_minimum_size = BOX_MIN_SIZE
	mc.mouse_filter = Control.MOUSE_FILTER_STOP
	mc.gui_input.connect(_on_drag_gui_input)
	add_child(mc)
	margin_container = mc

	panel_container = PanelContainer.new()
	panel_container.custom_minimum_size = BOX_MIN_SIZE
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
	panel_style.content_margin_bottom = 8
	panel_container.add_theme_stylebox_override("panel", panel_style)
	mc.add_child(panel_container)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	panel_container.add_child(vbox)

	# Header bar (direct drag handle + Clear button)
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
	header_hbox.add_theme_constant_override("separation", 8)
	header_hbox.mouse_filter = Control.MOUSE_FILTER_PASS
	header_panel.add_child(header_hbox)

	var title_label := Label.new()
	title_label.text = "Macro Output"
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_label.add_theme_font_size_override("font_size", 14)
	title_label.add_theme_color_override("font_color", Color(0.95, 0.80, 0.55, 1.0))
	header_hbox.add_child(title_label)

	clear_button = Button.new()
	clear_button.text = "Clear"
	clear_button.focus_mode = Control.FOCUS_NONE
	clear_button.custom_minimum_size = Vector2(52, 22)
	clear_button.add_theme_font_size_override("font_size", 12)
	clear_button.pressed.connect(clear_output)
	header_hbox.add_child(clear_button)

	# Scrollable text output area
	output_label = RichTextLabel.new()
	output_label.bbcode_enabled = false
	output_label.scroll_following = true
	output_label.fit_content = false
	output_label.selection_enabled = false
	output_label.custom_minimum_size = Vector2(420, 190)
	output_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	output_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	output_label.mouse_filter = Control.MOUSE_FILTER_PASS
	output_label.mouse_default_cursor_shape = Control.CURSOR_MOVE
	output_label.add_theme_font_size_override("normal_font_size", 22)
	output_label.add_theme_constant_override("outline_size", 2)
	output_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	vbox.add_child(output_label)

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


func on_move_ui_on() -> void:
	_is_direct_dragging = false
	move_ui_bg.show()


func on_move_ui_off() -> void:
	move_ui_bg.hide()
