class_name Vignette
extends CanvasLayer
## A soft darkening toward the screen corners (post-processing). Strength comes from the graphics
## level; 0 hides it. Sits under the interface so panels stay clean.

const SHADER: String = """shader_type canvas_item;
uniform float strength = 0.3;
void fragment() {
	vec2 uv = SCREEN_UV - 0.5;
	uv.x *= 1.1;
	float edge = smoothstep(0.32, 0.82, length(uv));
	COLOR = vec4(0.02, 0.025, 0.04, edge * strength);
}
"""

var _rect: ColorRect = null
var _material: ShaderMaterial = null
var strength: float = 0.0


func _ready() -> void:
	layer = 5
	name = "Vignette"
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = SHADER
	_material = ShaderMaterial.new()
	_material.shader = shader
	_rect.material = _material
	add_child(_rect)
	set_strength(strength)


func set_strength(amount: float) -> void:
	strength = clampf(amount, 0.0, 0.6)
	if _material != null:
		_material.set_shader_parameter("strength", strength)
	visible = strength > 0.001
