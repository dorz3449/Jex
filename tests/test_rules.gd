extends SceneTree

## Headless regression tests: godot --headless --path . --script res://tests/test_rules.gd

const Rules = preload("res://scripts/game_rules.gd")
const Move = preload("res://scripts/locomotion_math.gd")

var _failures: int = 0
var _checks: int = 0


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error("FAIL: " + label)
	else:
		print("PASS: " + label)


func _initialize() -> void:
	_test_breakers_and_lift()
	_test_phase_transitions()
	_test_creature_noise_rules()
	_test_locomotion_math()
	print("JEX tests: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _test_breakers_and_lift() -> void:
	var active: Array = [false, false, false]
	_check(not Rules.all_breakers_on(active), "lift starts locked")
	_check(Rules.activate_breaker(active, 0), "first breaker activates")
	_check(not Rules.activate_breaker(active, 0), "same breaker cannot count twice")
	_check(not Rules.activate_breaker(active, 9), "out-of-range breaker is rejected")
	_check(Rules.activate_breaker(active, 1), "second breaker activates")
	_check(Rules.breakers_on(active) == 2, "two breakers counted")
	_check(not Rules.lift_unlocked(active), "lift stays locked at two breakers")
	_check(Rules.activate_breaker(active, 2), "third breaker activates")
	_check(Rules.all_breakers_on(active), "three breakers power the lift")
	_check(Rules.lift_unlocked(active), "lift unlocks at three breakers")
	_check(Rules.can_escape(active, true), "lift escape works when powered and inside")
	_check(not Rules.can_escape(active, false), "must be inside the lift to escape")


func _test_phase_transitions() -> void:
	var locked: Array = [false, false, false]
	var powered: Array = [true, true, true]
	_check(Rules.next_phase(Rules.Phase.PLAYING, locked, false, false) == Rules.Phase.PLAYING, "round starts playing")
	_check(Rules.next_phase(Rules.Phase.PLAYING, locked, false, true) == Rules.Phase.CAUGHT, "creature capture ends the round")
	_check(Rules.next_phase(Rules.Phase.PLAYING, locked, true, false) == Rules.Phase.PLAYING, "locked lift cannot be entered for a win")
	_check(Rules.next_phase(Rules.Phase.PLAYING, powered, true, false) == Rules.Phase.ESCAPED, "powered lift escape wins")
	_check(Rules.next_phase(Rules.Phase.CAUGHT, powered, true, false) == Rules.Phase.CAUGHT, "caught state is terminal until restart")
	_check(Rules.next_phase(Rules.Phase.ESCAPED, powered, true, true) == Rules.Phase.ESCAPED, "escaped state is terminal until restart")
	_check(not Rules.creature_can_capture(Rules.Phase.CAUGHT, 0.2, true), "no capture after round over")
	_check(Rules.creature_can_capture(Rules.Phase.PLAYING, 1.0, true), "capture within reach with line of sight")
	_check(not Rules.creature_can_capture(Rules.Phase.PLAYING, 1.0, false), "walls block capture")


func _test_creature_noise_rules() -> void:
	var heat := Rules.noise_heat(0.0, 0.8)
	_check(is_equal_approx(heat, 0.56), "noise raises creature heat")
	_check(is_equal_approx(Rules.noise_heat(1.3, 1.0), 1.4), "heat is capped")
	_check(is_equal_approx(Rules.decay_heat(heat, 1.0), 0.44), "quiet decays heat")
	_check(Rules.decay_heat(0.02, 1.0) == 0.0, "heat never goes negative")
	_check(Rules.creature_speed(2.0, 0.0) < Rules.creature_speed(2.0, 1.0), "louder noise makes the listener faster")


func _test_locomotion_math() -> void:
	var basis := Basis.IDENTITY
	var push := Move.hand_push_velocity(Vector3(0.0, -0.03, 0.0), basis, 1.0 / 60.0)
	_check(push.y > 1.0, "pushing a hand down launches the body upward")
	var side := Move.hand_push_velocity(Vector3(0.02, 0.0, 0.0), basis, 1.0 / 60.0)
	_check(side.x < -1.0, "dragging a hand sideways pushes the body the opposite way")
	var capped := Move.clamp_velocity(Vector3(100.0, 0.0, 0.0))
	_check(is_equal_approx(capped.length(), Move.MAX_SPEED), "body speed is capped")
	_check(Move.noise_from_push(0.2) == 0.0, "gentle contact is quiet")
	_check(Move.noise_from_push(7.0) > 0.9, "hard push is loud")
	_check(Move.apply_air_drag(Vector3(10.0, 0.0, 0.0), 0.1).x < 10.0, "air drag slows coasting")
	_check(Move.ground_drag(Vector3(10.0, 0.0, 0.0), 0.5).x < 10.0, "ground drag slows sliding")
	_check(Move.impulse_from_landing(-2.0) == 0.0, "soft landing is quiet")
	_check(Move.impulse_from_landing(-11.0) == 1.0, "hard landing is loud")
