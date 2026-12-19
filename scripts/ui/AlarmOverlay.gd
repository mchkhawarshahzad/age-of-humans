class_name AlarmOverlay
extends ColorRect

## A pulsing red glow around the edge of the screen while the village bell is ringing.

const SHADER_CODE: String = """
shader_type canvas_item;
uniform float strength = 1.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = smoothstep(0.35, 1.25, length(p));
	float pulse = 0.65 + 0.35 * sin(TIME * 4.5);
	COLOR = vec4(0.85, 0.05, 0.03, edge * pulse * 0.62 * strength);
}
"""


func _init() -> void:
	name = "AlarmOverlay"
	color = Color.WHITE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var shader := Shader.new()
	shader.code = SHADER_CODE
	var shader_material := ShaderMaterial.new()
	shader_material.shader = shader
	material = shader_material


func set_ringing(active: bool) -> void:
	visible = active
