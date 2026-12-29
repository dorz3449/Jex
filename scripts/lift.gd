class_name Lift
extends Node3D

## The pump-room lift. Its gate holds a collision barrier until all three
## breakers are live, then opens so the player can step into the escape zone.

var unlocked: bool = false
var escaped: bool = false

var _gate_body: StaticBody3D
var _gate_shape: CollisionShape3D
var _barrier_mesh: MeshInstance3D
var _barrier_mat: StandardMaterial3D
var _sign_label: Label3D
var _lamp: OmniLight3D
var _lamp_mesh: MeshInstance3D
var _lamp_mat: StandardMaterial3D
var _interior_light: OmniLight3D
var _floor_light: OmniLight3D


func setup() -> void:
	name = "Lift"
	var frame := _mat(Color(0.075, 0.11, 0.125), 0.4, 0.82)
	var floor_mat := _mat(Color(0.11, 0.15, 0.16), 0.55, 0.65)
	var trim := _mat(Color(0.68, 0.48, 0.14), 0.55, 0.35, Color(0.42, 0.24, 0.04), 0.4)
	_barrier_mat = _mat(Color(0.55, 0.08, 0.06), 0.25, 0.1, Color(1.0, 0.12, 0.07), 1.4)
	_barrier_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_barrier_mat.albedo_color.a = 0.28
	_barrier_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_lamp_mat = _mat(Color(0.42, 0.06, 0.05), 0.3, 0.1, Color(1.0, 0.15, 0.08), 2.5)

	_add_box(self, Vector3(0.0, 0.125, 0.0), Vector3(2.8, 0.25, 2.5), floor_mat, true)
	_add_box(self, Vector3(0.0, 0.26, 1.18), Vector3(2.35, 0.025, 0.08), trim, false)
	_add_box(self, Vector3(0.0, 0.26, -1.18), Vector3(2.35, 0.025, 0.08), trim, false)

	# Corner posts, side walls and back wall are solid.
	for x in [-1.34, 1.34]:
		_add_box(self, Vector3(x, 1.52, 1.06), Vector3(0.16, 2.8, 0.16), frame, true)
		_add_box(self, Vector3(x, 1.52, -1.06), Vector3(0.16, 2.8, 0.16), frame, true)
		_add_box(self, Vector3(x, 1.52, 0.0), Vector3(0.12, 2.7, 2.0), frame, true)
	_add_box(self, Vector3(0.0, 2.95, 0.0), Vector3(2.9, 0.18, 2.4), frame, true)
	_add_box(self, Vector3(0.0, 1.55, -1.14), Vector3(2.7, 2.8, 0.16), frame, true)
	_add_box(self, Vector3(0.0, 2.86, 0.85), Vector3(2.7, 0.2, 0.16), frame, false)
	_add_box(self, Vector3(0.0, 0.55, -1.04), Vector3(2.5, 0.08, 0.08), trim, false)
	_add_box(self, Vector3(0.0, 1.05, -1.04), Vector3(2.5, 0.08, 0.08), trim, false)
	_add_box(self, Vector3(0.0, 1.55, -1.04), Vector3(2.5, 0.08, 0.08), trim, false)
	_add_box(self, Vector3(0.0, 2.05, -1.04), Vector3(2.5, 0.08, 0.08), trim, false)
	_add_box(self, Vector3(0.0, 2.55, -1.04), Vector3(2.5, 0.08, 0.08), trim, false)

	# Closed gate barrier at the front opening.
	_gate_body = StaticBody3D.new()
	_gate_body.name = "LiftGate"
	_gate_body.collision_layer = 1
	_gate_body.collision_mask = 0
	_gate_body.position = Vector3(0.0, 1.55, 1.08)
	add_child(_gate_body)
	_gate_shape = CollisionShape3D.new()
	var gate_box := BoxShape3D.new()
	gate_box.size = Vector3(2.55, 2.65, 0.18)
	_gate_shape.shape = gate_box
	_gate_body.add_child(_gate_shape)

	var barrier_mesh := BoxMesh.new()
	barrier_mesh.size = Vector3(2.48, 2.56, 0.06)
	_barrier_mesh = MeshInstance3D.new()
	_barrier_mesh.name = "Barrier"
	_barrier_mesh.mesh = barrier_mesh
	_barrier_mesh.material_override = _barrier_mat
	_barrier_mesh.position = Vector3(0.0, 1.52, 1.08)
	add_child(_barrier_mesh)

	# Overhead sign and status lamp.
	_add_box(self, Vector3(0.0, 3.55, 0.28), Vector3(3.0, 0.95, 0.12), frame, false)
	_sign_label = Label3D.new()
	_sign_label.name = "LiftSign"
	_sign_label.text = "LIFT 03\nNO POWER"
	_sign_label.font_size = 72
	_sign_label.pixel_size = 0.0044
	_sign_label.width = 700.0
	_sign_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sign_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sign_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sign_label.modulate = Color(1.0, 0.37, 0.26)
	_sign_label.outline_modulate = Color(0.02, 0.025, 0.03)
	_sign_label.outline_size = 14
	_sign_label.position = Vector3(0.0, 3.55, 0.35)
	add_child(_sign_label)

	_lamp = OmniLight3D.new()
	_lamp.position = Vector3(0.0, 3.0, 0.85)
	_lamp.light_color = Color(1.0, 0.18, 0.1)
	_lamp.light_energy = 1.0
	_lamp.omni_range = 7.0
	_lamp.omni_attenuation = 1.45
	_lamp.shadow_enabled = false
	add_child(_lamp)

	_lamp_mesh = MeshInstance3D.new()
	var lamp_sphere := SphereMesh.new()
	lamp_sphere.radius = 0.13
	lamp_sphere.height = 0.26
	lamp_sphere.radial_segments = 12
	lamp_sphere.rings = 6
	_lamp_mesh.mesh = lamp_sphere
	_lamp_mesh.material_override = _lamp_mat
	_lamp_mesh.position = Vector3(0.0, 3.02, 0.72)
	add_child(_lamp_mesh)

	_interior_light = OmniLight3D.new()
	_interior_light.position = Vector3(0.0, 2.35, 0.0)
	_interior_light.light_color = Color(0.16, 1.0, 0.56)
	_interior_light.light_energy = 0.0
	_interior_light.omni_range = 5.5
	_interior_light.omni_attenuation = 1.5
	_interior_light.shadow_enabled = false
	add_child(_interior_light)

	_floor_light = OmniLight3D.new()
	_floor_light.position = Vector3(0.0, 0.8, 2.2)
	_floor_light.light_color = Color(1.0, 0.28, 0.15)
	_floor_light.light_energy = 0.45
	_floor_light.omni_range = 3.5
	_floor_light.omni_attenuation = 1.7
	_floor_light.shadow_enabled = false
	add_child(_floor_light)


func set_unlocked(value: bool) -> void:
	unlocked = value
	if unlocked:
		_gate_shape.set_deferred("disabled", true)
		_barrier_mesh.visible = false
		_sign_label.text = "LIFT 03\nONLINE"
		_sign_label.modulate = Color(0.42, 1.0, 0.72)
		_lamp.light_color = Color(0.18, 1.0, 0.58)
		_lamp.light_energy = 2.2
		_lamp_mat.albedo_color = Color(0.1, 0.55, 0.3)
		_lamp_mat.emission = Color(0.14, 1.0, 0.55)
		_lamp_mat.emission_energy_multiplier = 3.0
		_barrier_mat.emission = Color(0.14, 1.0, 0.55)
		_interior_light.light_energy = 2.1
		_floor_light.light_color = Color(0.18, 1.0, 0.58)
		_floor_light.light_energy = 1.1
	else:
		_gate_shape.set_deferred("disabled", false)
		_barrier_mesh.visible = true


func set_escaped() -> void:
	escaped = true
	_sign_label.text = "PRESSURE\nRESTORED"
	_sign_label.modulate = Color(0.72, 1.0, 0.84)
	_lamp.light_energy = 3.0
	_interior_light.light_energy = 3.2
	_floor_light.light_energy = 1.8


func is_inside(world_pos: Vector3) -> bool:
	var local := to_local(world_pos)
	return absf(local.x) < 1.05 and absf(local.z) < 0.96 and local.y > -0.15 and local.y < 2.95


func _process(_delta: float) -> void:
	if _lamp == null:
		return
	var pulse := 0.86 + 0.14 * sin(Time.get_ticks_msec() * 0.005)
	if not unlocked:
		pulse *= 0.78 + 0.22 * sin(Time.get_ticks_msec() * 0.013) * sin(Time.get_ticks_msec() * 0.013)
	_lamp.light_energy = (2.2 if unlocked else 1.0) * pulse
	if _barrier_mesh.visible:
		_barrier_mat.emission_energy_multiplier = 1.1 + 0.5 * sin(Time.get_ticks_msec() * 0.008)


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


func _add_box(parent: Node3D, position: Vector3, size: Vector3, material: Material, collider: bool) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	parent.add_child(instance)
	if collider:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = position
		parent.add_child(body)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		body.add_child(shape)
	return instance
