class_name StarfieldController
extends Node

## Держит звёздное поле в размерах видимой области мира.

const MARGIN: float = 64.0
const RESIZE_THRESHOLD: float = 48.0

var _starfield: GPUParticles2D
var _applied_size: Vector2 = Vector2.ZERO


func setup(starfield: GPUParticles2D) -> void:
	_starfield = starfield


func sync() -> void:
	if _starfield == null:
		return
	var rect := Utils.get_visible_world_rect()
	var size := rect.size
	if _applied_size == Vector2.ZERO:
		apply(rect)
		return
	if absf(size.x - _applied_size.x) <= RESIZE_THRESHOLD and absf(size.y - _applied_size.y) <= RESIZE_THRESHOLD:
		return
	apply(rect)


func apply(rect: Rect2) -> void:
	if _starfield == null:
		return
	_starfield.position = rect.get_center()
	var mat := _starfield.process_material as ParticleProcessMaterial
	if mat != null:
		mat.emission_box_extents = Vector3(
			rect.size.x * 0.5 + MARGIN,
			rect.size.y * 0.5 + MARGIN,
			1.0
		)
	_applied_size = rect.size
