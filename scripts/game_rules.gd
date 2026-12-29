class_name GameRules
extends RefCounted

## Deterministic rules for the pump-room prototype.

enum Phase { PLAYING, CAUGHT, ESCAPED }

const BREAKERS_REQUIRED := 3


static func activate_breaker(active: Array, index: int) -> bool:
	if index < 0 or index >= active.size():
		return false
	if bool(active[index]):
		return false
	active[index] = true
	return true


static func breakers_on(active: Array) -> int:
	var count := 0
	for value in active:
		if bool(value):
			count += 1
	return count


static func all_breakers_on(active: Array) -> bool:
	return active.size() >= BREAKERS_REQUIRED and breakers_on(active) >= BREAKERS_REQUIRED


static func lift_unlocked(active: Array) -> bool:
	return all_breakers_on(active)


static func can_escape(active: Array, inside_lift: bool) -> bool:
	return lift_unlocked(active) and inside_lift


static func next_phase(current: int, breaker_active: Array, inside_lift: bool, creature_reached_player: bool) -> int:
	if current != Phase.PLAYING:
		return current
	if creature_reached_player:
		return Phase.CAUGHT
	if can_escape(breaker_active, inside_lift):
		return Phase.ESCAPED
	return Phase.PLAYING


static func creature_can_capture(phase: int, distance: float, line_of_sight: bool, capture_radius: float = 1.15) -> bool:
	return phase == Phase.PLAYING and line_of_sight and distance <= capture_radius


static func creature_speed(base_speed: float, heat: float) -> float:
	return base_speed * (1.0 + 0.55 * clampf(heat, 0.0, 1.0))


static func decay_heat(heat: float, dt: float, rate: float = 0.12) -> float:
	return maxf(0.0, heat - rate * dt)


static func noise_heat(current_heat: float, intensity: float) -> float:
	return clampf(current_heat + intensity * 0.7, 0.0, 1.4)
