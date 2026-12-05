# Copyright 2025
# All rights reserved.
# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

extends MovableCanvasLayer

@onready var move_ui_bg: Panel = %MoveUIBG
@onready var debuff_container: HBoxContainer = $MarginContainer/HBoxContainer

var _screen_vignette: ScreenVignette


func _ready():
	section_key = "player_debuffs"
	GameEvents.ui_ready.connect(on_ui_ready)
	var root_scene := owner if owner != null else get_tree().current_scene
	if root_scene != null and root_scene.get_node_or_null("%P4Seq") != null:
		_screen_vignette = ScreenVignette.new()
		_screen_vignette.name = "ScreenVignette"
		add_child(_screen_vignette)
		debuff_container.child_entered_tree.connect(_on_debuff_added)


func _on_debuff_added(node: Node) -> void:
	call_deferred("_check_debuff_vignette", node)


func _check_debuff_vignette(node: Node) -> void:
	if not is_instance_valid(node) or not (node is Debuff) or not _screen_vignette:
		return
	var debuff: Debuff = node
	if debuff.debuff_name == "entropy":
		_screen_vignette.flash(Color(0.95, 0.14, 0.08, 0.85))
	elif debuff.debuff_name == "dynamic_fluid":
		_screen_vignette.flash(Color(0.10, 0.48, 1.0, 0.85))


func _on_margin_container_gui_input(event: InputEvent) -> void:
	if not Global.is_moving_ui:
		return
	if event is InputEventMouseButton:
		on_container_mouse_button_event(event)


func on_move_ui_on():
	move_ui_bg.show()


func on_move_ui_off():
	move_ui_bg.hide()
