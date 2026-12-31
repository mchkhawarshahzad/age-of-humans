class_name MotionBlur
extends CanvasLayer
## Camera motion blur for Ultra and Cinematic: a full-screen pass that smears the picture along the way the
## camera is moving. Godot 4's Environment has no motion blur, so this reads the camera's own movement
## (pan, turn, zoom) and blurs the finished frame along that direction. Standing still costs nothing: the
## pass is hidden until the camera moves.

const MAX_BLUR: float = 0.012
const SHADER: String = """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform vec2 blur_dir = vec2(0.0);
void fragment() {
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 7; i++) {
		float t = float(i) / 6.0 - 0.5;
		sum += textureLod(screen_tex, SCREEN_UV + blur_dir * t, 0.0).rgb;
	}
	COLOR = vec4(sum / 7.0, 1.0);
}
"""

var _rect: ColorRect = null
var _material: ShaderMaterial = null
var _smooth: Vector2 = Vector2.ZERO
var _last_position: Vector3 = Vector3.ZERO
var _last_yaw: float = 0.0
var _have_last: bool = false
var enabled: bool = false


func _init() -> void:
	layer = 1
	name = "MotionBlur"
	var shader := Shader.new()
	shader.code = SHADER
	_material = ShaderMaterial.new()
	_material.shader = shader
	_rect = ColorRect.new()
	_rect.material = _material
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.visible = false
	add_child(_rect)


## The blur, in screen UV, for a camera that moved `moved` (world units, x/z on the ground) and turned
## `turned` radians since the last frame, at `delta` seconds per frame. Pure: easy to test.
static func blur_vector(moved: Vector2, turned: float, delta: float, view_height: float) -> Vector2:
	if delta <= 0.0:
		return Vector2.ZERO
	var speed: Vector2 = moved / delta
	# World speed relative to how much ground the screen shows; a turn sweeps the picture sideways.
	var scale: float = 1.0 / maxf(view_height, 1.0)
	var v := Vector2(speed.x * scale * 0.0035 + turned / delta * 0.02, speed.y * scale * 0.0035)
	return v.limit_length(MAX_BLUR)


func track(camera: Camera3D, delta: float) -> void:
	if not enabled or camera == null:
		_rect.visible = false
		_have_last = false
		return
	var yaw: float = camera.global_rotation.y
	if _have_last:
		var moved := Vector2(camera.global_position.x - _last_position.x, camera.global_position.z - _last_position.z)
		# Move into the camera's own frame so "right" on screen is +x.
		moved = moved.rotated(yaw)
		var target: Vector2 = blur_vector(moved, wrapf(yaw - _last_yaw, -PI, PI), delta, camera.global_position.y)
		_smooth = _smooth.lerp(target, clampf(delta * 14.0, 0.0, 1.0))
	_last_position = camera.global_position
	_last_yaw = yaw
	_have_last = true
	var strong: bool = _smooth.length() > 0.0008
	_rect.visible = strong
	if strong:
		_material.set_shader_parameter("blur_dir", _smooth)
