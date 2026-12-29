class_name LocomotionMath
extends RefCounted

## Pure arm-push locomotion math. No scene or input dependencies, so it can be
## verified headlessly before an APK is built.

const PUSH_GAIN := 0.88
const MAX_SPEED := 12.5
const MAX_PUSH_DELTA := 14.0


static func hand_push_velocity(local_delta: Vector3, body_basis: Basis, dt: float) -> Vector3:
	if dt <= 0.0:
		return Vector3.ZERO
	var world_delta: Vector3 = body_basis * local_delta
	var raw: Vector3 = -world_delta / dt * PUSH_GAIN
	if raw.length() > MAX_PUSH_DELTA:
		raw = raw.normalized() * MAX_PUSH_DELTA
	return raw


static func clamp_velocity(value: Vector3, max_speed: float = MAX_SPEED) -> Vector3:
	if value.length() > max_speed:
		return value.normalized() * max_speed
	return value


static func noise_from_push(push_speed: float) -> float:
	return clampf((push_speed - 0.35) / 6.5, 0.0, 1.0)


static func apply_air_drag(value: Vector3, dt: float, drag: float = 0.16) -> Vector3:
	return value * maxf(0.0, 1.0 - drag * dt)


static func ground_drag(value: Vector3, dt: float, friction: float = 5.5) -> Vector3:
	var horizontal := Vector3(value.x, 0.0, value.z)
	var speed := horizontal.length()
	if speed <= 0.001:
		return value
	var new_speed := maxf(0.0, speed - friction * dt)
	return Vector3(value.x / speed * new_speed, value.y, value.z / speed * new_speed)


static func impulse_from_landing(vertical_speed: float) -> float:
	return clampf((-vertical_speed - 3.0) / 8.0, 0.0, 1.0)
