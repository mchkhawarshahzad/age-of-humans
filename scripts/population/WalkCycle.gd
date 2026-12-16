class_name WalkCycle
extends RefCounted

## Procedural walking for flat 2D figures: a stride phase that advances with the
## distance actually travelled, a hop on every step, a sway from foot to foot
## and a facing flip. Stand still and it settles back to a neutral pose.

const STRIDE_PER_PIXEL: float = 0.42
const MIN_STEP: float = 0.05

var phase: float = 0.0
var moving: bool = false
var facing: float = 1.0
var _last: Vector2 = Vector2.INF


## Call every frame with the node's world position. Returns true when the pose
## changed enough to be worth a redraw.
func update(world_position: Vector2, camera_rotation: float) -> bool:
	if _last == Vector2.INF:
		_last = world_position
		return false
	var step: Vector2 = world_position - _last
	_last = world_position
	var was_moving: bool = moving
	moving = step.length() > MIN_STEP
	if moving:
		phase += step.length() * STRIDE_PER_PIXEL
		var local: Vector2 = step.rotated(-camera_rotation)
		if absf(local.x) > 0.02:
			facing = 1.0 if local.x > 0.0 else -1.0
		return true
	return was_moving


func hop() -> float:
	return -absf(sin(phase)) * 3.0 if moving else 0.0


func sway() -> float:
	return sin(phase) * 0.09 if moving else 0.0


## Left/right foot lift in pixels for drawn boots.
func foot(side: int) -> float:
	if not moving:
		return 0.0
	return maxf(0.0, sin(phase + (PI if side > 0 else 0.0))) * -2.5


## Applies hop, sway and facing around the feet; call before drawing the body.
func apply(canvas: CanvasItem) -> void:
	canvas.draw_set_transform(Vector2(0.0, hop()), sway(), Vector2(facing, 1.0))
