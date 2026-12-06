# Copyright 2026
# All rights reserved.
# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

extends Node
class_name OverheadMarkerManager

const MARKER_FILES := {
	"bind1": "res://scenes/ui/macros/markers/mark_link1.png",
	"bind2": "res://scenes/ui/macros/markers/mark_link2.png",
	"ignore1": "res://scenes/ui/macros/markers/mark_stop1.png",
	"ignore2": "res://scenes/ui/macros/markers/mark_stop2.png",
	"attack1": "res://scenes/ui/macros/markers/mark_tar1.png",
	"attack2": "res://scenes/ui/macros/markers/mark_tar2.png",
	"attack3": "res://scenes/ui/macros/markers/mark_tar3.png",
	"attack4": "res://scenes/ui/macros/markers/mark_tar4.png",
	"circle": "res://scenes/ui/macros/markers/mark_shape1.png",
	"cross": "res://scenes/ui/macros/markers/mark_shape2.png",
	"square": "res://scenes/ui/macros/markers/mark_shape3.png",
	"triangle": "res://scenes/ui/macros/markers/mark_shape4.png"
}

const TARGET_MARKER_PATH := "Lockon/TargetMarker"
const MARKER_QUAD_SIZE := Vector2(2.2, 2.2)

const P4_NEO1_MARK_TIME := 14.0
const P4_NEO2_MARK_TIME := 29.0
const P4_SHORT_CLEAR_TIME := 64.2
const P4_LONG_CLEAR_TIME := 89.2

var _textures: Dictionary = {}
var _p4_seq: Node = null
var _p4_anim: AnimationPlayer = null
var _neo1_bots_marked := false
var _neo2_bots_marked := false
var _short_bots_cleared := false
var _long_bots_cleared := false


func _ready() -> void:
	_load_textures()
	call_deferred("_bind_p4_sequence")


func _load_textures() -> void:
	for key: String in MARKER_FILES:
		var path: String = MARKER_FILES[key]
		if not FileAccess.file_exists(path):
			continue
		var bytes := FileAccess.get_file_as_bytes(path)
		if bytes.is_empty():
			continue
		var img := Image.new()
		if img.load_png_from_buffer(bytes) == OK:
			_textures[key] = ImageTexture.create_from_image(img)


func _bind_p4_sequence() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		set_process(false)
		return
	_p4_seq = scene.get_node_or_null("%P4Seq")
	if _p4_seq:
		_p4_anim = _p4_seq.get_node_or_null("%P4Anim")
	if _p4_seq == null or _p4_anim == null:
		set_process(false)


func _process(_delta: float) -> void:
	if _p4_seq == null or _p4_anim == null:
		set_process(false)
		return
	if not _p4_anim.is_playing():
		return
	var t := _p4_anim.current_animation_position
	if not _neo1_bots_marked and t >= P4_NEO1_MARK_TIME:
		_neo1_bots_marked = true
		_apply_p4_bot_markers(1)
	if not _neo2_bots_marked and t >= P4_NEO2_MARK_TIME:
		_neo2_bots_marked = true
		_apply_p4_bot_markers(2)
	if not _short_bots_cleared and t >= P4_SHORT_CLEAR_TIME:
		_short_bots_cleared = true
		_clear_p4_bot_markers(["bind1", "bind2"])
	if not _long_bots_cleared and t >= P4_LONG_CLEAR_TIME:
		_long_bots_cleared = true
		_clear_p4_bot_markers(["ignore1", "ignore2"])


func resolve_marker_key(raw_key: String) -> String:
	var key := raw_key.strip_edges().to_lower()
	if key == "clear":
		return "clear"
	if key == "short_spread":
		return "bind1" if Global.player_role_key in Global.SUP_ROLE_KEYS else "bind2"
	if key == "long_spread":
		return "ignore1" if Global.player_role_key in Global.SUP_ROLE_KEYS else "ignore2"
	if MARKER_FILES.has(key):
		return key
	return ""


func detect_marker_from_macro(macro: Dictionary) -> String:
	if macro.has("marker"):
		var explicit := str(macro.get("marker", ""))
		if explicit.is_empty():
			return ""
		return resolve_marker_key(explicit)

	var text_lower := str(macro.get("text", "")).to_lower()
	for key: String in MARKER_FILES:
		if text_lower.contains(key):
			return key
	if text_lower.contains("short spread"):
		return resolve_marker_key("short_spread")
	if text_lower.contains("long spread"):
		return resolve_marker_key("long_spread")
	return ""


func toggle_player_marker(raw_key: String) -> void:
	var resolved := resolve_marker_key(raw_key)
	if resolved.is_empty():
		return
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	if resolved == "clear":
		clear_marker(player)
		return
	if get_marker_key(player) == resolved:
		clear_marker(player)
	else:
		set_marker(player, resolved)


func get_marker_key(character: Node) -> String:
	if character == null:
		return ""
	var holder := character.get_node_or_null(TARGET_MARKER_PATH)
	if holder == null or holder.get_child_count() == 0:
		return ""
	return str(holder.get_child(0).get_meta("marker_key", ""))


func set_marker(character: Node, marker_key: String) -> void:
	if character == null or not _textures.has(marker_key):
		return
	var holder := character.get_node_or_null(TARGET_MARKER_PATH)
	if holder == null:
		return
	clear_marker(character)

	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.disable_receive_shadows = true
	mat.albedo_texture = _textures[marker_key]

	var quad := QuadMesh.new()
	quad.size = MARKER_QUAD_SIZE
	quad.material = mat

	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = "OverheadMarker_" + marker_key
	mesh_inst.mesh = quad
	mesh_inst.set_meta("marker_key", marker_key)
	holder.add_child(mesh_inst)


func clear_marker(character: Node) -> void:
	if character == null:
		return
	var holder := character.get_node_or_null(TARGET_MARKER_PATH)
	if holder == null:
		return
	for child in holder.get_children():
		holder.remove_child(child)
		child.queue_free()


func _apply_p4_bot_markers(neo_num: int) -> void:
	var party = _p4_seq.get("party")
	if not (party is Dictionary) or party.is_empty():
		return
	var short_water_neo_1: bool = bool(_p4_seq.get("short_water_neo_1"))
	var is_short := (neo_num == 1 and short_water_neo_1) or (neo_num == 2 and not short_water_neo_1)
	var is_fake: bool = bool(_p4_seq.get("neo_1_fake")) if neo_num == 1 else bool(_p4_seq.get("neo_2_fake"))
	var keys_dict = _p4_seq.get("party_neo_1_keys") if neo_num == 1 else _p4_seq.get("party_neo_2_keys")
	if not (keys_dict is Dictionary):
		return

	var sup_spread_role := str(keys_dict.get("water_sup" if is_fake else "light_sup", ""))
	var dps_spread_role := str(keys_dict.get("water_dps" if is_fake else "light_dps", ""))
	var sup_marker := "bind1" if is_short else "ignore1"
	var dps_marker := "bind2" if is_short else "ignore2"

	var player_role := Global.player_role_key
	if party.has(sup_spread_role) and (Global.spectate_mode or sup_spread_role != player_role):
		set_marker(party[sup_spread_role], sup_marker)
	if party.has(dps_spread_role) and (Global.spectate_mode or dps_spread_role != player_role):
		set_marker(party[dps_spread_role], dps_marker)


func _clear_p4_bot_markers(marker_keys: Array) -> void:
	var party = _p4_seq.get("party")
	if not (party is Dictionary):
		return
	var player_role := Global.player_role_key
	for role_key in party:
		if not Global.spectate_mode and str(role_key) == player_role:
			continue
		var character = party[role_key]
		if get_marker_key(character) in marker_keys:
			clear_marker(character)
