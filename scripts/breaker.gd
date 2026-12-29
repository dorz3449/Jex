class_name Breaker
extends Node3D

## A wall-mounted pump breaker. The lever is thrown by pushing a hand through its
## handle volume; the first two attempts on an already-live breaker do nothing.

signal activated(breaker: Breaker)

var index: int = 0
var is_on: bool = false

var _lever_pivot: Node3D
var _status_mesh: MeshInstance3D
var _light: OmniLight3D
var _lever_mat: StandardMaterial3D
var _status_mat: StandardMaterial3D
var _base_mat: StandardMaterial3D
var _interaction_local := Vector3(0.0, 0.2, 0.55)


func setup(p_index: int, title_text: String) -> void:
	index = p_index
	name = "Breaker%d" % (index + 1)

	_base_mat = _mat(Color(0.075, 0.1, 0.115), 0.48, 0.72)
	var trim_mat := _mat(Color(0.28, 0.2, 0.12), 0.62, 0.55)
	var stripe_mat := _mat(Color(0.72, 0.5, 0.12), 0.58, 0.15, Color(0.55, 0.34, 0.04), 0.55)
	_lever_mat = _mat(Color(0.55, 0.13, 0.1), 0.45, 0.45, Color(0.5, 0.05, 0.03), 0.8)
	_status_mat = _mat(Color(0.4, 0.05, 0.04), 0.35, 0.1, Color(1.0, 0.18, 0.1), 2.4)

	_add_box(self, Vector3(0.0, 0.0, 0.0), Vector3(0.96, 1.16, 0.22), _base_mat)
	_add_box(self, Vector3(0.0, 0.83, 0.02), Vector3(1.04, 0.46, 0.16), trim_mat)
	_add_box(self, Vector3(0.0, 0.55, 0.125), Vector3(0.86, 0.05, 0.03), stripe_mat)
	_add_box(self, Vector3(0.0, -0.56, 0.125), Vector3(0.86, 0.05, 0.03), stripe_mat)
	_add_box(self, Vector3(-0.38, 0.0, 0.125), Vector3(0.06, 0.7, 0.03), trim_mat)
	_add_box(self, Vector3(0.38, 0.0, 0.125), Vector3(0.06, 0.7, 0.03), trim_mat)

	for i in range(3):
		var bolt := _add_sphere(self, Vector3(-0.38 + i * 0.38, -0.48, 0.14), 0.035, trim_mat)
		bolt.scale = Vector3(1.0, 1.0, 0.55)

	_status_mesh = _add_sphere(self, Vector3(0.0, 0.56, 0.15), 0.085, _status_mat)
	_status_mesh.scale = Vector3(1.0, 1.0, 0.55)

	_lever_pivot = Node3D.new()
	_lever_pivot.name = "LeverPivot"
	_lever_pivot.position = Vector3(0.0, 0.02, 0.17)
	_lever_pivot.rotation.z = deg_to_rad(-30.0)
	add_child(_lever_pivot)

	var lever_arm := _add_box(_lever_pivot, Vector3(0.0, 0.2, 0.04), Vector3(0.1, 0.48, 0.11), _lever_mat)
	lever_arm.name = "LeverArm"
	var lever_knob := _add_sphere(_lever_pivot, Vector3(0.0, 0.46, 0.08), 0.12, _status_mat)
	lever_knob.name = "LeverKnob"
	lever_knob.scale = Vector3(1.0, 1.0, 0.9)

	var sign := Label3D.new()
	sign.name = "BreakerSign"
	sign.text = title_text
	sign.font_size = 42
	sign.pixel_size = 0.0025
	sign.width = 420.0
	sign.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sign.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sign.modulate = Color(1.0, 0.78, 0.36)
	sign.outline_modulate = Color(0.02, 0.025, 0.03)
	sign.outline_size = 12
	sign.position = Vector3(0.0, 0.84, 0.112)
	add_child(sign)

	_light = OmniLight3D.new()
	_light.name = "BreakerLamp"
	_light.position = Vector3(0.0, 0.35, 0.65)
	_light.light_color = Color(1.0, 0.2, 0.1)
	_light.light_energy = 0.55
	_light.omni_range = 5.0
	_light.omni_attenuation = 1.6
	_light.shadow_enabled = false
	add_child(_light)


func get_interaction_point() -> Vector3:
	return global_transform * _interaction_local


func try_hand(hand_pos: Vector3, hand_speed: float, trigger: float) -> bool:
	if is_on:
		return false
	if hand_pos.distance_to(get_interaction_point()) > 0.68:
		return false
	if hand_speed < 0.18 and trigger < 0.5:
		return false
	return activate()


func activate() -> bool:
	if is_on:
		return false
	is_on = true
	var on_color := Color(0.16, 1.0, 0.56)
	var on_glow := Color(0.12, 1.0, 0.52)
	_lever_mat.albedo_color = on_color
	_lever_mat.emission = on_glow
	_lever_mat.emission_energy_multiplier = 1.5
	_status_mat.albedo_color = on_color
	_status_mat.emission = on_glow
	_status_mat.emission_energy_multiplier = 2.8
	_light.light_color = on_color
	_light.light_energy = 1.8
	var tween := create_tween()
	tween.tween_property(_lever_pivot, "rotation:z", deg_to_rad(56.0), 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	activated.emit(self)
	return true


func _process(_delta: float) -> void:
	if _light == null:
		return
	var base := 1.7 if is_on else 0.5
	var pulse := 0.86 + 0.14 * sin(Time.get_ticks_msec() * 0.004 + float(index) * 1.7)
	if not is_on:
		pulse *= 0.72 + 0.28 * sin(Time.get_ticks_msec() * 0.011 + float(index)) * sin(Time.get_ticks_msec() * 0.011 + float(index))
	_light.light_energy = base * pulse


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
