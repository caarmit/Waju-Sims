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

var _loadouts: Dictionary = {}
var _loadout_order: Array = []
var _active_loadout := "LPDU"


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
	macro_bar.macros_reordered.connect(_on_active_macros_reordered)
	macro_bar.loadout_selected.connect(_on_loadout_selected)
	macro_editor.loadouts_changed.connect(_on_loadouts_changed)

	_init_loadouts()
	_apply_loadouts_to_bar()


func _init_loadouts() -> void:
	_loadouts = SavedVariables.get_macro_loadouts()
	_loadout_order = SavedVariables.get_macro_loadout_order()
	_active_loadout = SavedVariables.get_active_macro_loadout()

	var needs_save := false

	if _loadouts.is_empty():
		var legacy_macros := SavedVariables.get_macros()
		_loadouts["LPDU"] = MacroEditor.LPDU_PRESETS.duplicate(true)
		_loadout_order = ["LPDU"]
		if not legacy_macros.is_empty() and not _macros_equal(legacy_macros, MacroEditor.LPDU_PRESETS):
			_loadouts["Custom"] = legacy_macros.duplicate(true)
			_loadout_order.append("Custom")
			_active_loadout = "Custom"
		else:
			_active_loadout = "LPDU"
		needs_save = true

	if not _loadouts.has(MacroEditor.PROTECTED_LOADOUT):
		_loadouts[MacroEditor.PROTECTED_LOADOUT] = MacroEditor.LPDU_PRESETS.duplicate(true)
		_loadout_order.push_front(MacroEditor.PROTECTED_LOADOUT)
		needs_save = true

	# Sanitize order array against loadouts dictionary
	var clean_order: Array = []
	for item in _loadout_order:
		var key := str(item)
		if _loadouts.has(key) and not clean_order.has(key):
			clean_order.append(key)
	for key in _loadouts:
		var key_str := str(key)
		if not clean_order.has(key_str):
			clean_order.append(key_str)
	if clean_order != _loadout_order:
		_loadout_order = clean_order
		needs_save = true

	if not _loadouts.has(_active_loadout):
		_active_loadout = str(_loadout_order[0])
		needs_save = true

	if needs_save:
		SavedVariables.save_macro_loadouts(_loadouts, _loadout_order, _active_loadout)


func _macros_equal(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in range(a.size()):
		if not (a[i] is Dictionary) or not (b[i] is Dictionary):
			return false
		if str(a[i].get("name", "")) != str(b[i].get("name", "")) \
				or str(a[i].get("text", "")) != str(b[i].get("text", "")):
			return false
	return true


func _get_active_macros() -> Array:
	if _loadouts.has(_active_loadout) and _loadouts[_active_loadout] is Array:
		return _loadouts[_active_loadout]
	return []


func _apply_loadouts_to_bar() -> void:
	macro_bar.set_loadouts(_loadout_order, _active_loadout)
	macro_bar.set_macros(_get_active_macros())


func _on_macro_triggered(macro: Dictionary) -> void:
	var text := str(macro.get("text", ""))
	var color_hex := str(macro.get("color", "#ffffff"))
	var clear_first := bool(macro.get("clear_first", false))
	macro_output_box.append_macro_text(text, color_hex, clear_first)

	var marker_key := marker_manager.detect_marker_from_macro(macro)
	if not marker_key.is_empty():
		marker_manager.toggle_player_marker(marker_key)


func _on_edit_macros_requested() -> void:
	macro_editor.open_editor(_loadouts, _loadout_order, _active_loadout)


func _on_loadout_selected(loadout_name: String) -> void:
	if not _loadouts.has(loadout_name):
		return
	_active_loadout = loadout_name
	SavedVariables.save_macro_loadouts(_loadouts, _loadout_order, _active_loadout)
	_apply_loadouts_to_bar()


func _on_active_macros_reordered(updated_macros: Array) -> void:
	_loadouts[_active_loadout] = updated_macros.duplicate(true)
	SavedVariables.save_macro_loadouts(_loadouts, _loadout_order, _active_loadout)
	macro_bar.set_macros(updated_macros)


func _on_loadouts_changed(loadouts: Dictionary, order: Array, active_name: String) -> void:
	_loadouts = loadouts.duplicate(true)
	_loadout_order = order.duplicate(true)
	_active_loadout = active_name
	SavedVariables.save_macro_loadouts(_loadouts, _loadout_order, _active_loadout)
	_apply_loadouts_to_bar()
