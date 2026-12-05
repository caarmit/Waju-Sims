# Copyright 2026
# All rights reserved.
# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

extends CanvasLayer
class_name ScreenVignette

const VIGNETTE_SHADER_CODE := """
shader_type canvas_item;

uniform vec4 vignette_color : source_color = vec4(1.0, 0.15, 0.1, 0.85);
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float edge_start : hint_range(0.0, 1.0) = 0.55;

void fragment() {
	vec2 centered = (UV - vec2(0.5)) * 2.0;
	float box_dist = max(abs(centered.x), abs(centered.y));
	float radial_dist = length(centered);
	float edge = mix(box_dist, radial_dist, 0.45);
	float mask = smoothstep(edge_start, 1.15, edge);
	COLOR = vec4(vignette_color.rgb, mask * intensity * vignette_color.a);
}
"""

var _rect: ColorRect
var _material: ShaderMaterial
var _tween: Tween


func _ready() -> void:
	layer = 5

	var shader := Shader.new()
	shader.code = VIGNETTE_SHADER_CODE

	_material = ShaderMaterial.new()
	_material.shader = shader
	_material.set_shader_parameter("intensity", 0.0)

	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.material = _material
	_rect.visible = false
	add_child(_rect)


func flash(color: Color, fade_in: float = 0.25, hold: float = 1.5, fade_out: float = 1.0) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()

	_material.set_shader_parameter("vignette_color", color)
	_material.set_shader_parameter("intensity", 0.0)
	_rect.visible = true

	_tween = create_tween()
	_tween.tween_method(_set_intensity, 0.0, 0.85, fade_in).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(hold)
	_tween.tween_method(_set_intensity, 0.85, 0.0, fade_out).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tween.tween_callback(func() -> void: _rect.visible = false)


func _set_intensity(val: float) -> void:
	_material.set_shader_parameter("intensity", val)
