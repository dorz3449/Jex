class_name WorldBuilder
extends RefCounted

## Builds the entire Pump Room from code. Every mesh is a Godot primitive shaped
## in code and every surface texture is a runtime-generated noise texture.

const BreakerScript = preload("res://scripts/breaker.gd")
const LiftScript = preload("res://scripts/lift.gd")

const ROOM_HALF_X := 13.0
const ROOM_HALF_Z := 12.0
const ROOM_HEIGHT := 11.0

var _root: Node3D
var _mats: Dictionary = {}
var _lamps: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func build(root: Node3D) -> Dictionary:
	_root = root
	_rng.seed = 77341
	_make_materials()
	_build_environment()
	_build_shell()
	_build_floor_details()
	_build_pumps()
	_build_climb_route()
	var breakers: Array = _build_breakers()
	var lift: Lift = _build_lift()
	_build_lift_approach()
	_build_intro_board()
	_build_signage()
	return {
		"breakers": breakers,
		"lift": lift,
		"lamps": _lamps,
		"spawn": Vector3(0.0, 0.06, 8.5),
		"creature_spawn": Vector3(-9.0, 0.06, -8.5),
	}


func _make_materials() -> void:
	_mats["rock"] = _noise_mat(Color(0.09, 0.125, 0.135), 0.95, 0.0, 11, 5.2, 0.9)
	_mats["rock_dark"] = _noise_mat(Color(0.045, 0.07, 0.08), 0.96, 0.0, 23, 5.5, 0.9)
	_mats["wet_floor"] = _noise_mat(Color(0.055, 0.095, 0.105), 0.3, 0.42, 31, 2.2, 1.2)
	_mats["rust"] = _noise_mat(Color(0.22, 0.14, 0.075), 0.8, 0.5, 41, 4.2, 1.3)
	_mats["metal"] = _mat(Color(0.075, 0.11, 0.125), 0.42, 0.8)
	_mats["metal_light"] = _mat(Color(0.16, 0.21, 0.22), 0.48, 0.72)
	_mats["hazard_yellow"] = _mat(Color(0.72, 0.48, 0.08), 0.55, 0.15, Color(0.45, 0.24, 0.02), 0.6)
	_mats["hazard_black"] = _mat(Color(0.018, 0.022, 0.025), 0.7, 0.1)
	_mats["cyan"] = _mat(Color(0.04, 0.38, 0.43), 0.3, 0.1, Color(0.12, 0.86, 0.95), 2.8)
	_mats["cyan_dim"] = _mat(Color(0.025, 0.18, 0.21), 0.35, 0.1, Color(0.05, 0.48, 0.56), 1.0)
	_mats["amber"] = _mat(Color(0.58, 0.32, 0.06), 0.35, 0.0, Color(1.0, 0.55, 0.14), 2.4)
	_mats["puddle"] = _mat(Color(0.02, 0.11, 0.145), 0.06, 0.86, Color(0.02, 0.16, 0.2), 0.38)
	_mats["puddle"].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats["puddle"].albedo_color.a = 0.88


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.004, 0.008, 0.012)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.16, 0.26, 0.3)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.08
	env.fog_enabled = true
	env.fog_light_color = Color(0.045, 0.105, 0.13)
	env.fog_light_energy = 0.35
	env.fog_density = 0.011
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.05
	var world_env := WorldEnvironment.new()
	world_env.name = "PumpRoomEnvironment"
	world_env.environment = env
	_root.add_child(world_env)

	_add_lamp(Vector3(0.0, 4.6, 8.2), Color(1.0, 0.62, 0.3), 1.25, 12.0)
	_add_lamp(Vector3(0.0, 7.0, 0.0), Color(0.24, 0.7, 0.8), 0.95, 18.0)
	_add_lamp(Vector3(-6.0, 1.1, 1.5), Color(0.14, 0.72, 0.82), 0.7, 8.0, false)
	_add_lamp(Vector3(6.5, 1.1, -8.0), Color(0.14, 0.72, 0.82), 0.65, 8.0, false)


func _build_shell() -> void:
	_add_box(Vector3(0.0, -0.25, 0.0), Vector3(26.0, 0.5, 24.0), _mats["wet_floor"], "PumpRoomFloor", true)
	_add_box(Vector3(0.0, 11.3, 0.0), Vector3(26.0, 0.6, 24.0), _mats["rock_dark"], "CavernCeiling", true)
	_add_box(Vector3(-13.4, 5.5, 0.0), Vector3(0.8, 11.0, 24.0), _mats["rock"], "WestWall", true)
	_add_box(Vector3(13.4, 5.5, 0.0), Vector3(0.8, 11.0, 24.0), _mats["rock"], "EastWall", true)
	_add_box(Vector3(0.0, 5.5, -12.4), Vector3(26.0, 11.0, 0.8), _mats["rock"], "NorthWall", true)
	_add_box(Vector3(0.0, 5.5, 12.4), Vector3(26.0, 11.0, 0.8), _mats["rock"], "SouthWall", true)

	for x in [-12.2, 12.2]:
		for z in [-11.2, 11.2]:
			_add_box(Vector3(x, 5.5, z), Vector3(1.7, 11.0, 1.7), _mats["rock_dark"], "CornerButtress", true)

	# Layered wall strata, kept shallow so they never disagree with wall collision.
	for i in range(6):
		var y := 1.8 + i * 1.55
		var depth := 0.14 + 0.05 * (i % 2)
		_add_box(Vector3(-12.98, y, 0.0), Vector3(depth, 0.22, 23.0), _mats["rock_dark"], "WestStrata", false)
		_add_box(Vector3(12.98, y + 0.4, 0.0), Vector3(depth, 0.22, 23.0), _mats["rock_dark"], "EastStrata", false)
		_add_box(Vector3(0.0, y + 0.2, -11.98), Vector3(25.0, 0.22, depth), _mats["rock_dark"], "NorthStrata", false)
		_add_box(Vector3(0.0, y + 0.5, 11.98), Vector3(25.0, 0.22, depth), _mats["rock_dark"], "SouthStrata", false)

	# Ceiling rock clusters and stalactites.
	for i in range(26):
		var x := _rng.randf_range(-11.5, 11.5)
		var z := _rng.randf_range(-10.5, 10.5)
		var radius := _rng.randf_range(0.25, 0.55)
		var length := _rng.randf_range(1.2, 3.4)
		_add_cone(Vector3(x, ROOM_HEIGHT - length * 0.5, z), radius, length, _mats["rock_dark"], true)

	for i in range(14):
		var side := -1.0 if i % 2 == 0 else 1.0
		var x := _rng.randf_range(-11.0, 11.0)
		var z := side * _rng.randf_range(9.8, 11.2)
		var radius := _rng.randf_range(0.3, 0.6)
		var length := _rng.randf_range(0.8, 2.0)
		_add_cone(Vector3(x, length * 0.5, z), radius, length, _mats["rock"], false, true)

	# Pale cave fungus clusters, no collision, marking safe edges.
	for pos in [Vector3(-11.6, 0.16, 7.4), Vector3(-11.2, 0.16, 1.8), Vector3(11.5, 0.16, 8.1), Vector3(9.4, 0.16, -9.9), Vector3(-6.8, 0.16, -9.0), Vector3(2.9, 0.16, -11.2)]:
		_add_fungus(pos)


func _build_floor_details() -> void:
	# Shallow water film crossing the middle of the pump room.
	var water := _add_cylinder(Vector3(0.0, 0.012, 0.6), 1.9, 0.016, _mats["puddle"], Vector3.ZERO, 24)
	water.scale = Vector3(1.0, 1.0, 2.25)
	water.name = "PumpWaterFilm"

	for item in [
		[Vector3(-5.2, 0.014, 5.4), 1.7, 0.72],
		[Vector3(5.8, 0.014, 3.6), 2.0, 0.62],
		[Vector3(0.4, 0.014, -4.8), 2.3, 0.58],
		[Vector3(-8.6, 0.014, 3.8), 1.2, 0.8],
		[Vector3(9.0, 0.014, -6.6), 1.4, 0.7],
		[Vector3(-4.0, 0.014, -8.8), 1.3, 0.76],
	]:
		var puddle := _add_cylinder(item[0], item[1], 0.018, _mats["puddle"], Vector3.ZERO, 24)
		puddle.scale = Vector3(1.0, 1.0, item[2])

	for pos in [Vector3(-2.6, 0.035, 4.0), Vector3(3.8, 0.035, -2.8), Vector3(0.0, 0.035, -7.2)]:
		_add_ripple(pos, 0.72)
		_add_ripple(pos, 1.1)

	_add_floor_grate(Vector3(0.0, 0.04, -1.8), Vector3(3.0, 0.06, 2.2))
	_add_floor_grate(Vector3(-4.5, 0.04, 7.2), Vector3(2.0, 0.06, 1.5))

	# Spawn ring.
	var ring := _add_torus(Vector3(0.0, 0.04, 8.5), 0.84, 0.92, _mats["cyan_dim"])
	ring.scale = Vector3(1.0, 1.0, 1.0)

	# Drain pipes hugging the walls.
	_add_pipe(Vector3(-12.2, 0.22, 9.6), Vector3(-12.2, 0.22, -9.6), 0.13, _mats["rust"], true)
	_add_pipe(Vector3(12.2, 0.22, -9.8), Vector3(12.2, 0.22, 9.6), 0.13, _mats["rust"], true)
	_add_pipe(Vector3(-9.0, 0.22, 11.15), Vector3(9.0, 0.22, 11.15), 0.12, _mats["rust"], true)


func _build_lift_approach() -> void:
	# Hazard band in front of the lift.
	for i in range(12):
		var x := -3.0 + i * 0.5 + 0.25
		var material: Material = _mats["hazard_yellow"] if i % 2 == 0 else _mats["hazard_black"]
		_add_box(Vector3(x, 0.025, -8.7), Vector3(0.5, 0.035, 0.74), material, "LiftHazardStripe", false)

	# Two guide rails leading to the lift.
	_add_box(Vector3(-1.55, 0.03, -9.4), Vector3(0.08, 0.035, 2.4), _mats["cyan_dim"], "LiftGuideRail", false)
	_add_box(Vector3(1.55, 0.03, -9.4), Vector3(0.08, 0.035, 2.4), _mats["cyan_dim"], "LiftGuideRail", false)
	_add_label("LIFT 03 // EVACUATION", Vector3(0.0, 4.95, -11.86), 0.0, 60, 0.0044, Color(0.88, 0.62, 0.26), 760.0)


func _build_pumps() -> void:
	_add_pump(Vector3(-7.6, 0.0, 5.8), 0.25, "PUMP 01\nWEST DRAIN")
	_add_pump(Vector3(7.2, 0.0, 5.0), -0.3, "PUMP 02\nPRESSURE")
	_add_pump(Vector3(7.7, 0.0, -4.8), 0.5, "PUMP 03\nRELAY")
	_add_pump(Vector3(-8.6, 0.0, -1.2), -0.15, "PUMP 04\nRETURN")


func _build_climb_route() -> void:
	# Route to breaker 1 on the west wall.
	_add_platform(Vector3(-12.0, 0.25, 5.0), Vector3(1.9, 0.5, 2.5), _mats["metal"], false)
	_add_platform(Vector3(-12.0, 0.78, 1.9), Vector3(1.5, 0.24, 1.8), _mats["rust"], true)

	# Route to breaker 2 on the east wall.
	_add_platform(Vector3(11.65, 1.2, 5.7), Vector3(2.6, 0.3, 2.3), _mats["metal"], true)
	_add_platform(Vector3(11.65, 2.2, 3.0), Vector3(2.6, 0.3, 2.3), _mats["metal"], true)
	_add_platform(Vector3(11.45, 2.75, -1.0), Vector3(3.0, 0.35, 3.5), _mats["metal"], true)
	_add_platform(Vector3(11.65, 3.25, -4.3), Vector3(2.5, 0.3, 2.1), _mats["rust"], true)

	# Route to breaker 3 above the lift.
	_add_platform(Vector3(10.1, 3.55, -7.0), Vector3(2.9, 0.35, 2.9), _mats["metal"], true)
	_add_platform(Vector3(8.6, 4.0, -8.9), Vector3(2.7, 0.3, 2.5), _mats["rust"], true)
	_add_platform(Vector3(7.2, 4.35, -10.8), Vector3(3.3, 0.35, 2.9), _mats["metal"], true)

	# Climbing pipes on all four walls. Each has a real collider so hands can
	# catch it while swinging.
	for y in [0.9, 1.9, 2.9, 4.0, 5.1, 6.2]:
		_add_pipe(Vector3(-12.86, y, -9.0), Vector3(-12.86, y, 9.4), 0.085, _mats["rust"], true)
		_add_pipe(Vector3(12.86, y, -10.2), Vector3(12.86, y, 9.4), 0.085, _mats["rust"], true)
	for y in [1.1, 2.2, 3.3, 4.4, 5.5, 6.6]:
		_add_pipe(Vector3(-10.2, y, -11.86), Vector3(10.2, y, -11.86), 0.085, _mats["rust"], true)
		_add_pipe(Vector3(-10.2, y, 11.86), Vector3(10.2, y, 11.86), 0.085, _mats["rust"], true)

	# Hand-hold rungs around the high breaker and above the lift.
	for x in [5.4, 6.2, 7.0, 7.8, 8.6]:
		_add_pipe(Vector3(x, 5.25, -11.62), Vector3(x, 5.25, -11.94), 0.06, _mats["metal_light"], true)
		_add_pipe(Vector3(x, 6.1, -11.62), Vector3(x, 6.1, -11.94), 0.06, _mats["metal_light"], true)
	for z in [-4.2, -3.4, -2.6]:
		for y in [3.5, 4.2]:
			_add_pipe(Vector3(12.58, y, z), Vector3(12.94, y, z), 0.06, _mats["metal_light"], true)


func _build_breakers() -> Array:
	var breakers: Array = []
	var specs := [
		[Vector3(-12.84, 1.7, 5.0), PI * 0.5, "BREAKER 1\nWEST LINE"],
		[Vector3(12.84, 3.55, -1.0), -PI * 0.5, "BREAKER 2\nNORTH LINE"],
		[Vector3(7.0, 5.55, -11.84), 0.0, "BREAKER 3\nRELAY LINE"],
	]
	for i in range(specs.size()):
		var spec: Array = specs[i]
		var breaker: Breaker = BreakerScript.new()
		_root.add_child(breaker)
		breaker.global_position = spec[0]
		breaker.rotation.y = spec[1]
		breaker.setup(i, spec[2])
		breakers.append(breaker)
	return breakers


func _build_lift() -> Lift:
	var lift: Lift = LiftScript.new()
	_root.add_child(lift)
	lift.global_position = Vector3(0.0, 0.0, -10.45)
	lift.setup()
	return lift


func _build_intro_board() -> void:
	var board := Node3D.new()
	board.name = "IntroBoard"
	board.position = Vector3(0.0, 3.35, 5.35)
	_root.add_child(board)
	_part_box(board, Vector3(0.0, 0.1, 0.0), Vector3(5.35, 2.25, 0.07), _mats["metal"], "IntroBacking", false)
	_part_box(board, Vector3(0.0, 1.25, 0.045), Vector3(5.1, 0.05, 0.04), _mats["cyan"], "IntroTopTrim", false)
	_part_box(board, Vector3(0.0, -1.05, 0.045), Vector3(5.1, 0.05, 0.04), _mats["amber"], "IntroBottomTrim", false)

	var title := Label3D.new()
	title.name = "IntroTitle"
	title.text = "JEX  //  ESCAPE THE PUMP ROOM"
	title.font_size = 92
	title.pixel_size = 0.0041
	title.width = 1400.0
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.modulate = Color(0.42, 0.92, 1.0)
	title.outline_modulate = Color(0.01, 0.02, 0.025)
	title.outline_size = 14
	title.position = Vector3(0.0, 0.72, 0.055)
	board.add_child(title)

	var body := Label3D.new()
	body.name = "IntroInstructions"
	body.text = "PUSH YOUR HANDS ON FLOORS AND WALLS TO LAUNCH, CLIMB AND COAST.\nWAKE 3 BREAKERS. REACH THE LIFT.\nTHE LISTENER FOLLOWS NOISE. HARD LANDINGS ARE LOUD."
	body.font_size = 46
	body.pixel_size = 0.0030
	body.width = 1560.0
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	body.modulate = Color(1.0, 0.8, 0.46)
	body.outline_modulate = Color(0.01, 0.02, 0.025)
	body.outline_size = 12
	body.position = Vector3(0.0, -0.2, 0.058)
	board.add_child(body)


func _build_signage() -> void:
	_add_label("PUMP ROOM 03", Vector3(-12.92, 4.15, 9.0), PI * 0.5, 64, 0.0045, Color(0.32, 0.78, 0.88), 620.0)
	_add_label("P1 // WEST LINE", Vector3(-12.92, 2.95, 5.0), PI * 0.5, 54, 0.0042, Color(1.0, 0.67, 0.28), 560.0)
	_add_label("P2 // NORTH LINE", Vector3(12.92, 4.5, 3.0), -PI * 0.5, 54, 0.0042, Color(1.0, 0.67, 0.28), 560.0)
	_add_label("P3 // RELAY LINE", Vector3(7.0, 6.75, -11.9), 0.0, 54, 0.0042, Color(1.0, 0.67, 0.28), 560.0)
	_add_label("PRESSURE FAILING", Vector3(0.0, 6.4, 11.9), PI, 52, 0.0041, Color(0.74, 0.24, 0.18), 560.0)


func _add_pump(world_pos: Vector3, yaw: float, title_text: String) -> void:
	var pump := Node3D.new()
	pump.name = "Pump"
	_root.add_child(pump)
	pump.position = world_pos
	pump.rotation.y = yaw

	_part_box(pump, Vector3(0.0, 0.5, 0.0), Vector3(2.2, 1.0, 1.8), _mats["metal"], "PumpBase", true)
	_part_box(pump, Vector3(0.0, 1.38, 0.0), Vector3(2.0, 1.1, 1.3), _mats["rust"], "PumpHousing", true)
	var drum := _part_cylinder(pump, Vector3(0.0, 1.38, 0.0), 0.56, 1.92, _mats["rust"], Vector3(0.0, 0.0, PI * 0.5), 16)
	drum.name = "PumpDrum"
	for x in [-0.98, 0.98]:
		var flange := _part_cylinder(pump, Vector3(x, 1.38, 0.0), 0.69, 0.15, _mats["metal_light"], Vector3(0.0, 0.0, PI * 0.5), 16)
		flange.name = "PumpFlange"
	for i in range(6):
		var angle := float(i) / 6.0 * TAU
		var bolt := _part_sphere(pump, Vector3(-0.98, 1.38 + cos(angle) * 0.52, sin(angle) * 0.52), 0.04, _mats["metal"])
		bolt.scale = Vector3(0.5, 1.0, 1.0)

	_part_box(pump, Vector3(0.0, 2.25, 0.0), Vector3(0.95, 0.52, 0.9), _mats["metal_light"], "PumpMotor", false)
	_add_pipe_local(pump, Vector3(-0.82, 1.95, 0.0), Vector3(-1.25, 0.3, 0.0), 0.085, _mats["rust"], false)
	_add_pipe_local(pump, Vector3(0.82, 1.95, 0.0), Vector3(1.25, 0.3, 0.0), 0.085, _mats["rust"], false)

	var wheel := _part_torus(pump, Vector3(0.0, 1.38, 1.0), 0.24, 0.34, _mats["metal_light"])
	wheel.rotation.x = deg_to_rad(90.0)
	_part_box(pump, Vector3(0.0, 1.38, 1.02), Vector3(0.52, 0.05, 0.05), _mats["metal_light"], "ValveSpoke", false)
	_part_box(pump, Vector3(0.0, 1.38, 1.02), Vector3(0.05, 0.52, 0.05), _mats["metal_light"], "ValveSpoke", false)

	_part_box(pump, Vector3(0.0, 0.52, 0.92), Vector3(1.75, 0.08, 0.04), _mats["hazard_yellow"], "PumpHazardBand", false)
	_add_label_to(pump, title_text, Vector3(0.0, 0.83, 0.93), 0.0, 44, 0.0029, Color(1.0, 0.72, 0.34), 480.0)

	var beacon := _part_sphere(pump, Vector3(0.0, 2.62, 0.0), 0.11, _mats["amber"])
	beacon.name = "PumpBeacon"
	_add_lamp(world_pos + Vector3(0.0, 2.62, 0.0), Color(1.0, 0.5, 0.16), 0.6, 4.6, false)


func _add_platform(center: Vector3, size: Vector3, material: Material, hazard_edge: bool) -> void:
	_add_box(center, size, material, "ClimbPlatform", true)
	var edge_mat: Material = _mats["hazard_yellow"] if hazard_edge else _mats["cyan_dim"]
	var front_z := center.z + size.z * 0.5 + 0.025
	var top_y := center.y + size.y * 0.5 + 0.012
	_add_box(Vector3(center.x, top_y, front_z), Vector3(size.x * 0.92, 0.028, 0.045), edge_mat, "PlatformEdge", false)
	_add_box(Vector3(center.x - size.x * 0.5 + 0.035, top_y, center.z), Vector3(0.045, 0.028, size.z * 0.92), edge_mat, "PlatformEdge", false)
	_add_box(Vector3(center.x + size.x * 0.5 - 0.035, top_y, center.z), Vector3(0.045, 0.028, size.z * 0.92), edge_mat, "PlatformEdge", false)
	# Grating slats on top.
	var slats := int(size.z / 0.35)
	for i in range(slats):
		var z := center.z - size.z * 0.5 + 0.22 + i * 0.35
		_add_box(Vector3(center.x, top_y + 0.004, z), Vector3(size.x * 0.86, 0.012, 0.055), _mats["metal_light"], "PlatformSlat", false)
	# Support brackets underneath.
	var brace_y := center.y - size.y * 0.5 - 0.25
	if center.y > 0.8:
		for x in [center.x - size.x * 0.32, center.x + size.x * 0.32]:
			_add_box(Vector3(x, brace_y, center.z - size.z * 0.2), Vector3(0.09, 0.5, 0.09), _mats["rust"], "PlatformBrace", false)


func _add_floor_grate(center: Vector3, size: Vector3) -> void:
	_add_box(center, size, _mats["metal"], "FloorGrate", false)
	var count := int(size.x / 0.3)
	for i in range(count):
		var x := center.x - size.x * 0.5 + 0.18 + i * 0.3
		_add_box(Vector3(x, center.y + 0.035, center.z), Vector3(0.06, 0.025, size.z * 0.9), _mats["metal_light"], "GrateBar", false)


func _add_ripple(center: Vector3, radius: float) -> void:
	var ripple := _add_torus(Vector3(center.x, 0.03, center.z), radius - 0.025, radius, _mats["cyan_dim"])
	ripple.name = "WaterRipple"
	ripple.scale = Vector3(1.0, 1.0, 0.62)


func _add_fungus(position: Vector3) -> void:
	for i in range(3):
		var offset := Vector3(_rng.randf_range(-0.35, 0.35), 0.0, _rng.randf_range(-0.35, 0.35))
		var stem_height := _rng.randf_range(0.16, 0.38)
		_add_cylinder(position + offset + Vector3(0.0, stem_height * 0.5, 0.0), 0.025, stem_height, _mats["cyan_dim"], Vector3.ZERO, 6)
		_add_sphere(position + offset + Vector3(0.0, stem_height + 0.03, 0.0), _rng.randf_range(0.06, 0.11), _mats["cyan"])


func _add_lamp(position: Vector3, color: Color, energy: float, light_range: float, with_fixture: bool = true) -> void:
	var light := OmniLight3D.new()
	light.name = "PumpRoomLamp"
	light.position = position
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	light.omni_attenuation = 1.55
	light.shadow_enabled = false
	_root.add_child(light)
	_lamps.append({
		"node": light,
		"energy": energy,
		"phase": _rng.randf_range(0.0, TAU),
		"speed": _rng.randf_range(1.1, 2.6),
	})
	if with_fixture:
		_add_sphere(position, 0.12, _mat(color, 0.25, 0.0, color, 3.0))


func _noise_mat(color: Color, roughness: float, metallic: float, seed: int, bump: float, uv_scale: float) -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.seed = seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.042
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 3

	var albedo_tex := NoiseTexture2D.new()
	albedo_tex.width = 128
	albedo_tex.height = 128
	albedo_tex.noise = noise
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.48, 1.0])
	ramp.colors = PackedColorArray([color.darkened(0.52), color, color.lightened(0.2)])
	albedo_tex.color_ramp = ramp

	var normal_tex := NoiseTexture2D.new()
	normal_tex.width = 128
	normal_tex.height = 128
	normal_tex.noise = noise
	normal_tex.as_normal_map = true
	normal_tex.bump_strength = bump

	var material := StandardMaterial3D.new()
	material.albedo_color = Color.WHITE
	material.albedo_texture = albedo_tex
	material.roughness = roughness
	material.metallic = metallic
	material.normal_enabled = true
	material.normal_texture = normal_tex
	material.normal_scale = 0.85
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	return material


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


func _add_box(position: Vector3, size: Vector3, material: Material, node_name: String, collider: bool) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	_root.add_child(instance)
	if collider:
		_add_box_collider(_root, position, size)
	return instance


func _add_box_collider(parent: Node3D, position: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Solid"
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = position
	parent.add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	return body


func _add_cylinder(position: Vector3, radius: float, height: float, material: Material, rotation_euler: Vector3, segments: int = 12) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	instance.rotation = rotation_euler
	_root.add_child(instance)
	return instance


func _add_cone(position: Vector3, radius: float, height: float, material: Material, down: bool = false, root_parent: bool = true) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius if down else 0.015
	mesh.bottom_radius = 0.015 if down else radius
	mesh.height = height
	mesh.radial_segments = 9
	mesh.rings = 1
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	_root.add_child(instance)
	return instance


func _add_sphere(position: Vector3, radius: float, material: Material, add_to_root: bool = true) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	if add_to_root:
		_root.add_child(instance)
	return instance


func _add_torus(position: Vector3, inner_radius: float, outer_radius: float, material: Material) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner_radius
	mesh.outer_radius = outer_radius
	mesh.rings = 20
	mesh.ring_segments = 7
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	_root.add_child(instance)
	return instance


func _add_pipe(a: Vector3, b: Vector3, radius: float, material: Material, collider: bool) -> MeshInstance3D:
	var offset := b - a
	var length := maxf(offset.length(), 0.01)
	var mid := a.lerp(b, 0.5)
	var q := Quaternion(Vector3.UP, offset / length)
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 10
	mesh.rings = 1
	var instance := MeshInstance3D.new()
	instance.name = "ClimbPipe"
	instance.mesh = mesh
	instance.material_override = material
	instance.transform = Transform3D(Basis(q), mid)
	_root.add_child(instance)
	if collider:
		var body := StaticBody3D.new()
		body.name = "PipeCollider"
		body.collision_layer = 1
		body.collision_mask = 0
		body.transform = Transform3D(Basis(q), mid)
		_root.add_child(body)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(radius * 1.7, length, radius * 1.7)
		shape.shape = box
		body.add_child(shape)
	return instance


func _add_pipe_local(parent: Node3D, a: Vector3, b: Vector3, radius: float, material: Material, collider: bool) -> MeshInstance3D:
	var offset := b - a
	var length := maxf(offset.length(), 0.01)
	var mid := a.lerp(b, 0.5)
	var q := Quaternion(Vector3.UP, offset / length)
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 10
	mesh.rings = 1
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.transform = Transform3D(Basis(q), mid)
	parent.add_child(instance)
	if collider:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.transform = Transform3D(Basis(q), mid)
		parent.add_child(body)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(radius * 1.7, length, radius * 1.7)
		shape.shape = box
		body.add_child(shape)
	return instance


func _part_box(parent: Node3D, position: Vector3, size: Vector3, material: Material, node_name: String, collider: bool) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	parent.add_child(instance)
	if collider:
		_add_box_collider(parent, position, size)
	return instance


func _part_cylinder(parent: Node3D, position: Vector3, radius: float, height: float, material: Material, rotation_euler: Vector3, segments: int = 12) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	instance.rotation = rotation_euler
	parent.add_child(instance)
	return instance


func _part_sphere(parent: Node3D, position: Vector3, radius: float, material: Material) -> MeshInstance3D:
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


func _part_torus(parent: Node3D, position: Vector3, inner_radius: float, outer_radius: float, material: Material) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner_radius
	mesh.outer_radius = outer_radius
	mesh.rings = 20
	mesh.ring_segments = 7
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	parent.add_child(instance)
	return instance


func _add_label(text: String, position: Vector3, rot_y: float, font_size: int, pixel_size: float, color: Color, width: float) -> Label3D:
	var label := Label3D.new()
	label.name = "Sign"
	label.text = text
	label.font_size = font_size
	label.pixel_size = pixel_size
	label.width = width
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.modulate = color
	label.outline_modulate = Color(0.01, 0.02, 0.025)
	label.outline_size = 12
	label.position = position
	label.rotation.y = rot_y
	_root.add_child(label)
	return label


func _add_label_to(parent: Node3D, text: String, position: Vector3, rot_y: float, font_size: int, pixel_size: float, color: Color, width: float) -> Label3D:
	var label := Label3D.new()
	label.name = "PumpLabel"
	label.text = text
	label.font_size = font_size
	label.pixel_size = pixel_size
	label.width = width
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.modulate = color
	label.outline_modulate = Color(0.01, 0.02, 0.025)
	label.outline_size = 10
	label.position = position
	label.rotation.y = rot_y
	parent.add_child(label)
	return label
