# Copyright 2026
# All rights reserved.
# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

extends Node
class_name MacroSystem

var macro_output_box: MacroOutputBox
var macro_bar: MacroBar
var macro_editor: MacroEditor
var marker_manager: OverheadMarkerManager
var _macros: Array = []


func _ready() -> void:
	marker_manager = OverheadMarkerManager.new()
	marker_manager.name = "OverheadMarkerManager"
	add_child(marker_manager)

	macro_output_box = MacroOutputBox.new()
	macro_output_box.name = "MacroOutputBox"
	add_child(macro_output_box)

	macro_bar = MacroBar.new()
	macro_bar.name = "MacroBar"
	add_child(macro_bar)

	macro_editor = MacroEditor.new()
	macro_editor.name = "MacroEditor"
	add_child(macro_editor)

	macro_bar.macro_triggered.connect(_on_macro_triggered)
	macro_bar.edit_macros_requested.connect(_on_edit_macros_requested)
	macro_bar.macros_reordered.connect(_on_macros_updated)
	macro_editor.macros_updated.connect(_on_macros_updated)

	_macros = SavedVariables.get_macros()
	if _macros.is_empty() and not SavedVariables.has_initialized_macros():
		_macros = MacroEditor.LPDU_PRESETS.duplicate(true)
		SavedVariables.save_macros(_macros)
	macro_bar.set_macros(_macros)


func _on_macro_triggered(macro: Dictionary) -> void:
	var text := str(macro.get("text", ""))
	var color_hex := str(macro.get("color", "#ffffff"))
	var clear_first := bool(macro.get("clear_first", false))
	macro_output_box.append_macro_text(text, color_hex, clear_first)

	var marker_key := marker_manager.detect_marker_from_macro(macro)
	if not marker_key.is_empty():
		marker_manager.toggle_player_marker(marker_key)


func _on_edit_macros_requested() -> void:
	macro_editor.open_editor(_macros)


func _on_macros_updated(updated_macros: Array) -> void:
	_macros = updated_macros.duplicate(true)
	SavedVariables.save_macros(_macros)
	macro_bar.set_macros(_macros)
