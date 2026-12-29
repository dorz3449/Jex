class_name Creature
extends CharacterBody3D

## "The Listener": an original eyeless, long-armed cave stalker.
## It wakes when the first breaker is struck, walks toward the loudest recent
## noise, speeds up while alerted, and catches the player on contact.

signal captured

const Rules = preload("res://scripts/game_rules.gd")

const BASE_SPEED := 2.15
const ACCEL := 5.2
const CAPTURE_RADIUS := 1.15
const ARRIVE_DISTANCE := 0.8
const PATROL_POINTS := [
	Vector3(-9.0, 0.0, -8.5),
	Vector3(-2.0, 0.0, -6.0),
	Vector3(2.5, 0.0, -8.0),
	Vector3(4.2, 0.0, 1.0),
	Vector3(-3.0, 0.0, 2.0),
	Vector3(0.0, 0.0, 6.0),
	Vector3(-6.0, 0.0, -3.0),
	Vector3(5.2, 0.0, -9.0),
]

var player: Player

var _awake: bool = false
var _stopped: bool = false
var _rig: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _lure_l: Node3D
var _lure_r: Node3D
var _lure_mat: StandardMaterial3D
var _lure_lights: Array[OmniLight3D] = []
var _creature_audio: AudioStreamPlayer3D

var _noise_position := Vector3.ZERO
var _alert_time: float = 0.0
var _heat: float = 0.0
var _patrol_index: int = 0
var _avoid_sign: float = 1.0
var _stuck_time: float = 0.0
var _time: float = 0.0
var _alert_flash: float = 0.0
var _captured_once: bool = false


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(50.0)
	safe_margin = 0.03
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	_build_body()


func setup(p_player: Player) -> void:
	player = p_player


func wake(alerted: bool = false) -> void:
	if _awake or _stopped:
		return
	_awake = true
	if alerted:
		_alert_time = 5.0
		_heat = 0.55
	else:
		_patrol_index = _nearest_patrol_index()
		_alert_time = 0.0
		_heat = 0.15
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(_rig, "position:y", 0.0, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_rig, "rotation:x", 0.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _creature_audio != null:
		_creature_audio.play()


func hear_noise(noise_pos: Vector3, intensity: float) -> void:
	if _stopped:
		return
	if not _awake:
		wake(false)
	_noise_position = Vector3(noise_pos.x, global_position.y, noise_pos.z)
	_alert_time = 7.0 + clampf(intensity, 0.0, 1.0) * 2.0
	_heat = Rules.noise_heat(_heat, intensity)
	_alert_flash = minf(1.0, _alert_flash + 0.6 + intensity * 0.5)


func stop() -> void:
	_stopped = true
	velocity = Vector3.ZERO
	if _creature_audio != null:
		_creature_audio.stop()


func is_awake() -> bool:
	return _awake


func _physics_process(delta: float) -> void:
	if _stopped or not _awake or player == null:
		return
	_alert_time = maxf(0.0, _alert_time - delta)
	_alert_flash = maxf(0.0, _alert_flash - delta * 2.0)
	_heat = Rules.decay_heat(_heat, delta, 0.12)

	var target: Vector3 = _noise_position if _alert_time > 0.0 else PATROL_POINTS[_patrol_index]
	var to_target := target - global_position
	to_target.y = 0.0
	var distance_to_target := to_target.length()
	var moving := true

	if distance_to_target < ARRIVE_DISTANCE:
		if _alert_time > 0.0:
			# Arrived at the sound. Sweep the ears around for a moment.
			velocity.x = move_toward(velocity.x, 0.0, ACCEL * delta)
			velocity.z = move_toward(velocity.z, 0.0, ACCEL * delta)
			moving = false
			_alert_time = minf(_alert_time, 0.75)
		else:
			_patrol_index = (_patrol_index + 1) % PATROL_POINTS.size()
			to_target = PATROL_POINTS[_patrol_index] - global_position
			to_target.y = 0.0

	if moving and to_target.length() > 0.05:
		var direction := to_target.normalized()
		if is_on_wall():
			direction = direction.rotated(Vector3.UP, _avoid_sign * 0.95)
		var speed := Rules.creature_speed(BASE_SPEED, _heat)
		if _alert_time > 0.0:
			speed *= 1.12
		velocity.x = move_toward(velocity.x, direction.x * speed, ACCEL * delta)
		velocity.z = move_toward(velocity.z, direction.z * speed, ACCEL * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, ACCEL * 2.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, ACCEL * 2.0 * delta)

	if is_on_floor():
		velocity.y = -0.25
	else:
		velocity.y -= 14.0 * delta
	move_and_slide()

	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	if moving and horizontal_speed < 0.35 and distance_to_target > 1.5:
		_stuck_time += delta
		if _stuck_time > 0.7:
			_avoid_sign = -_avoid_sign
			_stuck_time = 0.0
			if _alert_time <= 0.0:
				_patrol_index = (_patrol_index + 1) % PATROL_POINTS.size()
	else:
		_stuck_time = 0.0

	if not _captured_once and player.controls_enabled:
		var chest := global_position + Vector3(0.0, 1.2, 0.0)
		var anchor := player.get_body_center()
		var gap := chest.distance_to(anchor)
		if Rules.creature_can_capture(Rules.Phase.PLAYING, gap, _has_line_of_sight(chest, anchor), CAPTURE_RADIUS):
			_captured_once = true
			_stopped = true
			velocity = Vector3.ZERO
			if _creature_audio != null:
				_creature_audio.stop()
			captured.emit()


func _has_line_of_sight(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty()


func _nearest_patrol_index() -> int:
	var best := 0
	var best_distance := INF
	for i in range(PATROL_POINTS.size()):
		var distance := global_position.distance_squared_to(PATROL_POINTS[i])
		if distance < best_distance:
			best_distance = distance
			best = i
	return best


func _process(delta: float) -> void:
	_time += delta
	if _lure_mat != null:
		_lure_mat.emission_energy_multiplier = 2.0 + 0.7 * sin(_time * 3.0) + _alert_flash * 2.2
	for light in _lure_lights:
		light.light_energy = 1.2 + 0.45 * sin(_time * 3.0) + _alert_flash * 1.8
	if _rig == null:
		return
	if _awake and not _stopped:
		var flat_speed := Vector2(velocity.x, velocity.z).length()
		if flat_speed > 0.2:
			var direction := Vector3(velocity.x, 0.0, velocity.z).normalized()
			var target_yaw := atan2(-direction.x, -direction.z)
			_rig.rotation.y = lerp_angle(_rig.rotation.y, target_yaw, minf(1.0, delta * 4.5))
		_rig.position.y = -0.45 + 0.45 + 0.025 * sin(_time * 4.6) * minf(flat_speed / BASE_SPEED, 1.0)
		var swing := 0.32 * minf(flat_speed / BASE_SPEED, 1.0)
		_arm_l.rotation.x = sin(_time * 4.0) * swing
		_arm_r.rotation.x = -sin(_time * 4.0) * swing
		_lure_l.rotation.z = 0.32 + 0.1 * sin(_time * 2.7)
		_lure_r.rotation.z = -0.32 - 0.1 * sin(_time * 2.7 + 0.6)
		if _creature_audio != null and _creature_audio.playing:
			_creature_audio.pitch_scale = 0.78 + _heat * 0.34 + 0.04 * sin(_time * 3.1)
	elif not _awake:
		_rig.position.y = -0.45
		_rig.rotation.x = 0.32


func _build_body() -> void:
	var hide := _mat(Color(0.055, 0.078, 0.082), 0.84, 0.0, Color(0.01, 0.02, 0.02), 0.08)
	var wet := _mat(Color(0.08, 0.115, 0.112), 0.28, 0.18)
	var bone := _mat(Color(0.56, 0.53, 0.43), 0.68, 0.0)
	var pale := _mat(Color(0.43, 0.44, 0.37), 0.36, 0.05, Color(0.05, 0.055, 0.035), 0.2)
	var ear_inner := _mat(Color(0.28, 0.16, 0.08), 0.5, 0.0, Color(0.75, 0.38, 0.08), 0.7)
	_lure_mat = _mat(Color(1.0, 0.68, 0.25), 0.3, 0.0, Color(1.0, 0.55, 0.16), 2.6)

	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.42
	capsule.height = 2.2
	collider.shape = capsule
	collider.position = Vector3(0.0, 1.1, 0.0)
	add_child(collider)

	_rig = Node3D.new()
	_rig.name = "ListenerRig"
	_rig.position.y = -0.45
	_rig.rotation.x = 0.32
	add_child(_rig)

	var torso := _add_sphere(_rig, Vector3(0.0, 1.2, 0.0), 0.42, hide)
	torso.scale = Vector3(1.0, 1.25, 0.85)
	for i in range(4):
		var rib := _add_torus(_rig, Vector3(0.0, 0.98 + i * 0.16, 0.0), 0.37, 0.48, bone)
		rib.scale = Vector3(1.0, 1.0, 0.85)
	for i in range(3):
		var spike := _add_cone(_rig, Vector3(0.0, 1.1 + i * 0.18, 0.42), 0.085, 0.36, bone)
		spike.rotation.x = deg_to_rad(78.0)

	var neck := _add_between(_rig, Vector3(0.0, 1.62, -0.02), Vector3(0.0, 1.98, -0.18), 0.13, hide)
	neck.name = "Neck"

	var head := _add_sphere(_rig, Vector3(0.0, 2.1, -0.25), 0.33, pale)
	head.name = "EyelessHead"
	head.scale = Vector3(1.15, 0.9, 1.3)

	for side in [-1.0, 1.0]:
		var socket := _add_sphere(_rig, Vector3(side * 0.145, 2.15, -0.585), 0.075, hide)
		socket.scale = Vector3(1.0, 1.0, 0.32)

	var jaw := _add_box(_rig, Vector3(0.0, 1.9, -0.48), Vector3(0.48, 0.13, 0.4), hide)
	jaw.rotation.x = deg_to_rad(-12.0)
	for i in range(5):
		var tooth := _add_cone(_rig, Vector3(-0.16 + i * 0.08, 1.95, -0.6), 0.024, 0.14, bone)
		tooth.rotation.x = deg_to_rad(180.0)

	for side in [-1.0, 1.0]:
		var ear := _add_torus(_rig, Vector3(side * 0.48, 2.16, -0.18), 0.19, 0.33, hide)
		ear.rotation.z = deg_to_rad(90.0)
		ear.scale = Vector3(1.0, 1.0, 1.15)
		var dish := _add_sphere(_rig, Vector3(side * 0.485, 2.16, -0.18), 0.185, ear_inner)
		dish.rotation.z = deg_to_rad(90.0)
		dish.scale = Vector3(0.26, 1.0, 1.15)

	_lure_l = Node3D.new()
	_lure_l.position = Vector3(-0.16, 2.33, -0.12)
	_lure_l.rotation.z = 0.32
	_rig.add_child(_lure_l)
	_add_between(_lure_l, Vector3.ZERO, Vector3(0.0, 0.5, -0.06), 0.026, hide)
	var bulb_l := _add_sphere(_lure_l, Vector3(0.0, 0.54, -0.065), 0.075, _lure_mat)
	var light_l := OmniLight3D.new()
	light_l.position = bulb_l.position
	light_l.light_color = Color(1.0, 0.6, 0.22)
	light_l.light_energy = 1.3
	light_l.omni_range = 4.5
	light_l.omni_attenuation = 1.7
	light_l.shadow_enabled = false
	_lure_l.add_child(light_l)
	_lure_lights.append(light_l)

	_lure_r = Node3D.new()
	_lure_r.position = Vector3(0.16, 2.33, -0.12)
	_lure_r.rotation.z = -0.32
	_rig.add_child(_lure_r)
	_add_between(_lure_r, Vector3.ZERO, Vector3(0.0, 0.5, -0.06), 0.026, hide)
	var bulb_r := _add_sphere(_lure_r, Vector3(0.0, 0.54, -0.065), 0.075, _lure_mat)
	var light_r := OmniLight3D.new()
	light_r.position = bulb_r.position
	light_r.light_color = Color(1.0, 0.6, 0.22)
	light_r.light_energy = 1.3
	light_r.omni_range = 4.5
	light_r.omni_attenuation = 1.7
	light_r.shadow_enabled = false
	_lure_r.add_child(light_r)
	_lure_lights.append(light_r)

	_arm_l = _build_arm(_rig, -1.0, hide, bone)
	_arm_r = _build_arm(_rig, 1.0, hide, bone)

	for side in [-1.0, 1.0]:
		_add_between(_rig, Vector3(side * 0.32, 0.58, 0.18), Vector3(side * 0.4, 0.08, 0.34), 0.11, hide)
		_add_sphere(_rig, Vector3(side * 0.4, 0.05, 0.3), 0.13, wet)

	_creature_audio = AudioStreamPlayer3D.new()
	_creature_audio.name = "ListenerBreath"
	_creature_audio.stream = Sfx.get_stream("creature")
	_creature_audio.volume_db = -4.0
	_creature_audio.unit_size = 4.5
	_creature_audio.max_distance = 34.0
	add_child(_creature_audio)


func _build_arm(parent: Node3D, side: float, hide: Material, bone: Material) -> Node3D:
	var arm := Node3D.new()
	arm.name = "ArmLeft" if side < 0.0 else "ArmRight"
	arm.position = Vector3(side * 0.5, 1.52, -0.1)
	parent.add_child(arm)
	_add_between(arm, Vector3.ZERO, Vector3(0.0, -1.5, -0.1), 0.09, hide)
	var hand := _add_sphere(arm, Vector3(0.0, -1.56, -0.13), 0.145, bone)
	hand.scale = Vector3(1.0, 1.1, 1.15)
	for i in range(3):
		var claw := _add_cone(arm, Vector3(-0.085 + i * 0.085, -1.84, -0.22), 0.034, 0.36, bone)
		claw.rotation.x = deg_to_rad(-18.0)
	return arm


func _mat(color: Color, roughness: float, metallic: float, emission: Color = Color.BLACK, energy: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	if energy > 0.0:
		material.emission_enabled = true
		material.emission = emission
		material.emission_energy_multiplier = energy
	return material


func _add_box(parent: Node3D, position: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	parent.add_child(instance)
	return instance


func _add_sphere(parent: Node3D, position: Vector3, radius: float, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	parent.add_child(instance)
	return instance


func _add_torus(parent: Node3D, position: Vector3, inner_radius: float, outer_radius: float, material: Material) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner_radius
	mesh.outer_radius = outer_radius
	mesh.rings = 16
	mesh.ring_segments = 6
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	parent.add_child(instance)
	return instance


func _add_cone(parent: Node3D, position: Vector3, radius: float, height: float, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.006
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 7
	mesh.rings = 1
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	parent.add_child(instance)
	return instance


func _add_between(parent: Node3D, a: Vector3, b: Vector3, radius: float, material: Material) -> MeshInstance3D:
	var offset := b - a
	var length := maxf(offset.length(), 0.01)
	var q := Quaternion(Vector3.UP, offset / length)
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = length
	mesh.radial_segments = 8
	mesh.rings = 2
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.transform = Transform3D(Basis(q), a.lerp(b, 0.5))
	parent.add_child(instance)
	return instance
