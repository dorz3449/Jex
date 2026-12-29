class_name Player
extends CharacterBody3D

## First-person legless cave ape with arm-driven locomotion.
## In VR, moving a tracked hand while it touches a surface pushes the body the
## opposite way. Gravity, drag and collisions on the torso and head let the body
## coast, bounce and settle naturally. A keyboard/mouse fallback runs only when
## no OpenXR headset is present, for development and flat testing.

signal noise_made(pos: Vector3, intensity: float)
signal hand_contact(hand_pos: Vector3, hand_speed: float, trigger: float, side: int)

const HAND_RADIUS := 0.135
const HEAD_RADIUS := 0.18
const HAND_OFFSET := Vector3(0.0, -0.02, 0.03)
const FLAT_SPEED := 4.4
const PARTICLES_NONE := 0

var xr_active: bool = false
var controls_enabled: bool = true

var camera: XRCamera3D
var origin: XROrigin3D
var left_controller: XRController3D
var right_controller: XRController3D

var _torso_shape: CollisionShape3D
var _torso_capsule: CapsuleShape3D
var _hand_shape: SphereShape3D
var _head_shape: SphereShape3D
var _hand_query: PhysicsShapeQueryParameters3D
var _head_query: PhysicsShapeQueryParameters3D
var _wrist_label: Label3D
var _left_arm: MeshInstance3D
var _right_arm: MeshInstance3D

var _prev_left_local := Vector3.ZERO
var _prev_right_local := Vector3.ZERO
var _hand_ready := false
var _fall_speed := 0.0
var _push_noise_accum := 0.0
var _push_noise_cooldown := 0.0
var _haptic_cooldown := 0.0
var _head_bump_cooldown := 0.0
var _flat_yaw := 0.0
var _flat_pitch := 0.0
var _flat_anim_time := 0.0
var _last_was_on_floor := false


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.25
	floor_max_angle = deg_to_rad(48.0)
	safe_margin = 0.02
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED

	_torso_capsule = CapsuleShape3D.new()
	_torso_capsule.radius = 0.28
	_torso_capsule.height = 1.65
	_torso_shape = CollisionShape3D.new()
	_torso_shape.name = "TorsoAndHeadCollider"
	_torso_shape.shape = _torso_capsule
	_torso_shape.position = Vector3(0.0, 0.825, 0.0)
	add_child(_torso_shape)

	_hand_shape = SphereShape3D.new()
	_hand_shape.radius = HAND_RADIUS
	_head_shape = SphereShape3D.new()
	_head_shape.radius = HEAD_RADIUS
	_hand_query = PhysicsShapeQueryParameters3D.new()
	_hand_query.shape = _hand_shape
	_hand_query.collision_mask = 1
	_hand_query.collide_with_bodies = true
	_hand_query.collide_with_areas = false
	_head_query = PhysicsShapeQueryParameters3D.new()
	_head_query.shape = _head_shape
	_head_query.collision_mask = 1
	_head_query.collide_with_bodies = true
	_head_query.collide_with_areas = false

	origin = XROrigin3D.new()
	origin.name = "XROrigin"
	add_child(origin)
	camera = XRCamera3D.new()
	camera.name = "XRCamera"
	camera.current = true
	camera.near = 0.05
	camera.far = 80.0
	camera.fov = 78.0
	origin.add_child(camera)

	left_controller = _make_controller("left_hand", "LeftController")
	right_controller = _make_controller("right_hand", "RightController")
	_build_arms_and_hands()
	_detect_xr()


func _make_controller(tracker_name: String, node_name: String) -> XRController3D:
	var controller := XRController3D.new()
	controller.name = node_name
	controller.tracker = StringName(tracker_name)
	controller.pose = StringName("grip_pose")
	origin.add_child(controller)
	return controller


func _detect_xr() -> void:
	var xr_interface := XRServer.find_interface("OpenXR")
	if xr_interface != null and not xr_interface.is_initialized() and DisplayServer.get_name() != "headless":
		xr_interface.initialize()
	xr_active = xr_interface != null and xr_interface.is_initialized()
	if xr_active:
		get_viewport().use_xr = true
		camera.transform = Transform3D.IDENTITY
		call_deferred("_recenter_xr")
	else:
		camera.position = Vector3(0.0, 1.65, 0.0)
		camera.rotation = Vector3.ZERO
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_update_flat_hands(0.0)


func _recenter_xr() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if xr_active:
		XRServer.center_on_hmd(XRServer.RESET_BUT_KEEP_TILT, true)
		_hand_ready = false


func _build_arms_and_hands() -> void:
	var fur := _mat(Color(0.16, 0.24, 0.21), 0.94, 0.0, Color(0.02, 0.04, 0.035), 0.12)
	var skin := _mat(Color(0.34, 0.4, 0.37), 0.8, 0.0)
	var knuckle_mat := _mat(Color(0.56, 0.52, 0.42), 0.72, 0.0)

	for controller in [left_controller, right_controller]:
		var palm := MeshInstance3D.new()
		palm.name = "ApeHand"
		var palm_mesh := SphereMesh.new()
		palm_mesh.radius = 0.115
		palm_mesh.height = 0.23
		palm_mesh.radial_segments = 12
		palm_mesh.rings = 6
		palm.mesh = palm_mesh
		palm.material_override = skin
		palm.position = HAND_OFFSET
		palm.scale = Vector3(1.0, 0.9, 1.1)
		controller.add_child(palm)
		for i in range(4):
			var knuckle := MeshInstance3D.new()
			var knuckle_mesh := SphereMesh.new()
			knuckle_mesh.radius = 0.032
			knuckle_mesh.height = 0.064
			knuckle_mesh.radial_segments = 8
			knuckle_mesh.rings = 4
			knuckle.mesh = knuckle_mesh
			knuckle.material_override = knuckle_mat
			knuckle.position = Vector3(-0.07 + i * 0.047, -0.07, -0.03)
			controller.add_child(knuckle)

	_left_arm = _make_arm(fur, "LeftArm")
	_right_arm = _make_arm(fur, "RightArm")

	_wrist_label = Label3D.new()
	_wrist_label.name = "WristReadout"
	_wrist_label.font_size = 32
	_wrist_label.pixel_size = 0.0017
	_wrist_label.width = 560.0
	_wrist_label.outline_size = 10
	_wrist_label.outline_modulate = Color(0.01, 0.02, 0.025)
	_wrist_label.modulate = Color(1.0, 0.78, 0.38)
	_wrist_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_wrist_label.no_depth_test = true
	_wrist_label.position = Vector3(0.0, 0.23, 0.0)
	_wrist_label.text = "JEX\nBREAKERS 0/3\nLIFT LOCKED"
	left_controller.add_child(_wrist_label)


func _make_arm(material: Material, node_name: String) -> MeshInstance3D:
	var arm := MeshInstance3D.new()
	arm.name = node_name
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.07
	mesh.height = 1.0
	mesh.radial_segments = 8
	mesh.rings = 2
	arm.mesh = mesh
	arm.material_override = material
	arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	origin.add_child(arm)
	return arm


func _unhandled_input(event: InputEvent) -> void:
	if xr_active or not controls_enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		_flat_yaw -= motion.relative.x * 0.0022
		_flat_pitch = clampf(_flat_pitch - motion.relative.y * 0.0022, -1.3, 1.3)
		rotation.y = _flat_yaw
		camera.rotation.x = _flat_pitch


func _physics_process(delta: float) -> void:
	if not controls_enabled:
		velocity = Vector3.ZERO
		_update_visuals(delta)
		return
	if not xr_active:
		_flat_physics(delta)
		_update_visuals(delta)
		return
	_xr_physics(delta)
	_update_visuals(delta)


func _flat_physics(delta: float) -> void:
	var move := Vector3.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		move.z -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		move.z += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		move.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move.x += 1.0
	var world_dir := Basis(Vector3.UP, rotation.y) * move.normalized()
	var target := world_dir * FLAT_SPEED
	velocity.x = move_toward(velocity.x, target.x, 24.0 * delta)
	velocity.z = move_toward(velocity.z, target.z, 24.0 * delta)
	if is_on_floor():
		if Input.is_key_pressed(KEY_SPACE):
			velocity.y = 4.6
		elif velocity.y < 0.0:
			velocity.y = 0.0
	else:
		velocity.y -= 13.5 * delta
	velocity = LocomotionMath.apply_air_drag(velocity, delta, 0.05)
	var pre_vy := velocity.y
	move_and_slide()
	_check_landing(pre_vy)
	_update_collider_height()


func _xr_physics(delta: float) -> void:
	_push_noise_cooldown = maxf(0.0, _push_noise_cooldown - delta)
	_haptic_cooldown = maxf(0.0, _haptic_cooldown - delta)
	_head_bump_cooldown = maxf(0.0, _head_bump_cooldown - delta)

	var left_tracked := left_controller.get_has_tracking_data()
	var right_tracked := right_controller.get_has_tracking_data()
	if not _hand_ready:
		_prev_left_local = left_controller.position
		_prev_right_local = right_controller.position
		_hand_ready = true
		_update_collider_height()
		return

	var left_delta := left_controller.position - _prev_left_local
	var right_delta := right_controller.position - _prev_right_local
	_prev_left_local = left_controller.position
	_prev_right_local = right_controller.position

	var left_trigger := left_controller.get_float(&"trigger") if left_tracked else 0.0
	var right_trigger := right_controller.get_float(&"trigger") if right_tracked else 0.0

	var left_global := left_controller.global_position + left_controller.global_basis * HAND_OFFSET
	var right_global := right_controller.global_position + right_controller.global_basis * HAND_OFFSET
	var left_touch := left_tracked and _sphere_touches_environment(left_global, _hand_query)
	var right_touch := right_tracked and _sphere_touches_environment(right_global, _hand_query)

	var push_speed := 0.0
	if left_touch:
		push_speed = maxf(push_speed, _apply_hand_push(left_delta, delta, left_global, left_trigger, 0))
	if right_touch:
		push_speed = maxf(push_speed, _apply_hand_push(right_delta, delta, right_global, right_trigger, 1))

	_update_collider_height()

	if is_on_floor():
		if velocity.y < 0.0:
			velocity.y = 0.0
		velocity = LocomotionMath.ground_drag(velocity, delta, 5.5)
	else:
		velocity.y -= 13.5 * delta
	velocity = LocomotionMath.apply_air_drag(velocity, delta, 0.16)
	velocity = LocomotionMath.clamp_velocity(velocity, LocomotionMath.MAX_SPEED)

	var pre_vy := velocity.y
	move_and_slide()
	_check_landing(pre_vy)

	if push_speed > 0.35:
		_push_noise_accum += LocomotionMath.noise_from_push(push_speed) * delta
		if _push_noise_accum > 0.22 and _push_noise_cooldown <= 0.0:
			var intensity := clampf(_push_noise_accum, 0.18, 0.85)
			noise_made.emit(get_body_center(), intensity)
			Sfx.play("push", -12.0, 0.9)
			_push_noise_accum = 0.0
			_push_noise_cooldown = 0.4
	if push_speed > 3.0 and _haptic_cooldown <= 0.0:
		haptic(0.32, 0.06)
		_haptic_cooldown = 0.24

	if velocity.length() > 1.2 and _head_bump_cooldown <= 0.0 and _sphere_touches_environment(camera.global_position, _head_query):
		velocity *= 0.42
		if velocity.y > 0.0:
			velocity.y = 0.0
		_head_bump_cooldown = 0.55
		noise_made.emit(camera.global_position, 0.52)
		Sfx.play("bump", -9.0, 0.85)
		haptic(0.4, 0.09)


func _apply_hand_push(local_delta: Vector3, delta: float, hand_global: Vector3, trigger: float, side: int) -> float:
	var hand_speed := local_delta.length() / maxf(delta, 0.0001)
	hand_contact.emit(hand_global, hand_speed, trigger, side)
	var push_velocity := LocomotionMath.hand_push_velocity(local_delta, global_transform.basis, delta)
	var magnitude := push_velocity.length()
	if magnitude > 0.3:
		velocity += push_velocity
	return magnitude


func _check_landing(pre_vy: float) -> void:
	var on_floor := is_on_floor()
	if not on_floor:
		_fall_speed = maxf(_fall_speed, -pre_vy)
	elif not _last_was_on_floor:
		if _fall_speed > 3.0:
			var intensity := LocomotionMath.impulse_from_landing(-_fall_speed) * 0.8
			noise_made.emit(get_body_center(), intensity)
			Sfx.play("push", -9.0, 0.68)
			haptic(0.3, 0.08)
		_fall_speed = 0.0
	_last_was_on_floor = on_floor


func _update_collider_height() -> void:
	var head_local_y := camera.position.y
	if not xr_active:
		head_local_y = 1.65
	var height := clampf(head_local_y, 0.78, 1.85)
	_torso_capsule.height = height
	_torso_shape.position = Vector3(0.0, height * 0.5, 0.0)


func _sphere_touches_environment(world_pos: Vector3, query: PhysicsShapeQueryParameters3D) -> bool:
	query.transform = Transform3D(Basis.IDENTITY, world_pos)
	query.exclude = [get_rid()]
	var hits := get_world_3d().direct_space_state.intersect_shape(query, 1)
	return not hits.is_empty()


func _update_visuals(delta: float) -> void:
	_flat_anim_time += delta
	if not xr_active:
		_update_flat_hands(_flat_anim_time)
	var head_local := camera.position
	var head_basis := camera.basis
	var left_shoulder := head_local + head_basis * Vector3(-0.23, -0.28, 0.03)
	var right_shoulder := head_local + head_basis * Vector3(0.23, -0.28, 0.03)
	_pose_arm(_left_arm, left_shoulder, left_controller.position)
	_pose_arm(_right_arm, right_shoulder, right_controller.position)


func _update_flat_hands(time: float) -> void:
	if xr_active:
		return
	var cam_xf := camera.transform
	var bob := sin(time * 7.0) * 0.035
	left_controller.position = cam_xf * Vector3(-0.4, -0.36 + bob, -0.72)
	right_controller.position = cam_xf * Vector3(0.4, -0.36 - bob, -0.72)
	left_controller.rotation = camera.rotation + Vector3(0.25, 0.0, -0.18)
	right_controller.rotation = camera.rotation + Vector3(0.25, 0.0, 0.18)


func _pose_arm(arm: MeshInstance3D, shoulder: Vector3, hand: Vector3) -> void:
	var offset := hand - shoulder
	var length := maxf(offset.length(), 0.08)
	var direction := offset / length
	var q := Quaternion(Vector3.UP, direction)
	var basis := Basis(q) * Basis.from_scale(Vector3(1.0, length, 1.0))
	arm.transform = Transform3D(basis, shoulder.lerp(hand, 0.5))


func set_status(breakers_on: int, required: int, lift_online: bool, elapsed: float) -> void:
	if _wrist_label == null:
		return
	var minutes := int(elapsed) / 60
	var seconds := int(elapsed) % 60
	var lift_text := "LIFT ONLINE" if lift_online else "LIFT LOCKED"
	_wrist_label.text = "JEX  %02d:%02d\nBREAKERS %d/%d\n%s" % [minutes, seconds, breakers_on, required, lift_text]
	_wrist_label.modulate = Color(0.45, 1.0, 0.7) if lift_online else Color(1.0, 0.78, 0.38)


func get_head_position() -> Vector3:
	return camera.global_position


func get_body_center() -> Vector3:
	return global_position + Vector3(0.0, _torso_shape.position.y, 0.0)


func freeze_player() -> void:
	controls_enabled = false
	velocity = Vector3.ZERO
	if not xr_active and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func haptic(amplitude: float, duration: float) -> void:
	if not xr_active:
		return
	for controller in [left_controller, right_controller]:
		if controller.get_has_tracking_data():
			controller.trigger_haptic_pulse("haptic", 0.0, clampf(amplitude, 0.0, 1.0), duration, 0.0)


func wants_restart(button_center: Vector3) -> bool:
	if not xr_active:
		return Input.is_key_pressed(KEY_R) or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER)
	for controller in [left_controller, right_controller]:
		if not controller.get_has_tracking_data():
			continue
		if controller.is_button_pressed(&"ax_button") or controller.is_button_pressed(&"by_button"):
			return true
		if controller.global_position.distance_to(button_center) < 0.4 and controller.get_float(&"trigger") > 0.35:
			return true
	return false


func is_flat_interact_pressed() -> bool:
	return not xr_active and Input.is_key_pressed(KEY_E)


func teleport_to(world_pos: Vector3) -> void:
	global_position = world_pos
	velocity = Vector3.ZERO
	_hand_ready = false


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
