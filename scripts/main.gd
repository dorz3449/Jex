extends Node3D

## JEX - Escape the Pump Room (roadmap prototype).
## Solo VR horror objective: wake three pump breakers, then reach the powered
## lift before the noise-seeking Listener catches you. Restart is always offered
## after capture or escape.

const Rules = preload("res://scripts/game_rules.gd")
const WorldBuilderScript = preload("res://scripts/world_builder.gd")
const PlayerScript = preload("res://scripts/player.gd")
const CreatureScript = preload("res://scripts/creature.gd")

var _player: Player
var _creature: Creature
var _lift: Lift
var _breakers: Array = []
var _breaker_active: Array = [false, false, false]
var _lamps: Array = []
var _spawn := Vector3(0.0, 0.06, 8.5)

var _phase: int = Rules.Phase.PLAYING
var _elapsed: float = 0.0
var _wake_timer: float = 11.0
var _message: String = "THE PUMPS HAVE GONE QUIET. WAKE THE THREE BREAKERS."
var _interact_cooldown: float = 0.0

var _hud_layer: CanvasLayer
var _hud_label: Label
var _hud_flash: ColorRect
var _xr_active: bool = false

var _end_panel: Node3D
var _end_title: Label3D
var _end_body: Label3D
var _end_button_node: Node3D
var _end_button_mat: StandardMaterial3D
var _end_time: float = 0.0
var _restart_latched: bool = false

var _flash_time: float = 0.0
var _flash_duration: float = 0.0
var _flash_strength: float = 0.0
var _flash_color := Color.BLACK


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_game()
	_build_hud()
	_build_end_panel()
	_update_status_labels()


func _build_game() -> void:
	var builder: WorldBuilder = WorldBuilderScript.new()
	var data: Dictionary = builder.build(self)
	_breakers = data["breakers"]
	_lift = data["lift"]
	_lamps = data["lamps"]
	_spawn = data["spawn"]
	var creature_spawn: Vector3 = data["creature_spawn"]

	_player = PlayerScript.new()
	_player.name = "Player"
	add_child(_player)
	_player.global_position = _spawn
	_player.noise_made.connect(_on_noise_made)
	_player.hand_contact.connect(_on_hand_contact)
	_xr_active = _player.xr_active

	_creature = CreatureScript.new()
	_creature.name = "Listener"
	add_child(_creature)
	_creature.global_position = creature_spawn
	_creature.setup(_player)
	_creature.captured.connect(_on_captured)

	for breaker in _breakers:
		breaker.activated.connect(_on_breaker_activated)


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "FlatDebugHud"
	_hud_layer.layer = 10
	add_child(_hud_layer)

	_hud_flash = ColorRect.new()
	_hud_flash.name = "ScreenFlash"
	_hud_flash.anchor_right = 1.0
	_hud_flash.anchor_bottom = 1.0
	_hud_flash.color = Color(0.0, 0.0, 0.0, 0.0)
	_hud_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_hud_flash)

	_hud_label = Label.new()
	_hud_label.name = "Readout"
	_hud_label.position = Vector2(28.0, 22.0)
	_hud_label.size = Vector2(660.0, 330.0)
	_hud_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hud_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_label.add_theme_font_size_override("font_size", 22)
	_hud_label.add_theme_color_override("font_color", Color(1.0, 0.8, 0.46))
	_hud_label.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.025))
	_hud_label.add_theme_constant_override("outline_size", 8)
	_hud_layer.add_child(_hud_label)
	_hud_layer.visible = not _xr_active


func _build_end_panel() -> void:
	_end_panel = Node3D.new()
	_end_panel.name = "EndPanel"
	_end_panel.visible = false
	add_child(_end_panel)

	_ui_box(_end_panel, Vector3(0.0, 0.0, 0.0), Vector3(3.0, 1.82, 0.08), _mat(Color(0.035, 0.055, 0.065), 0.5, 0.55))
	_ui_box(_end_panel, Vector3(0.0, 0.82, 0.05), Vector3(2.8, 0.045, 0.035), _mat(Color(0.12, 0.62, 0.72), 0.3, 0.1, Color(0.12, 0.72, 0.84), 1.8))
	_ui_box(_end_panel, Vector3(0.0, -0.82, 0.05), Vector3(2.8, 0.045, 0.035), _mat(Color(0.66, 0.38, 0.08), 0.3, 0.1, Color(0.85, 0.45, 0.08), 1.4))

	_end_title = _ui_label(_end_panel, "", Vector3(0.0, 0.5, 0.065), 78, 0.0034, Color(0.5, 0.95, 1.0), 1180.0)
	_end_body = _ui_label(_end_panel, "", Vector3(0.0, 0.0, 0.065), 46, 0.0025, Color(1.0, 0.8, 0.48), 1180.0)

	var button_mat := _mat(Color(0.12, 0.42, 0.32), 0.35, 0.25, Color(0.14, 0.86, 0.52), 1.9)
	_end_button_mat = button_mat
	_ui_box(_end_panel, Vector3(0.0, -0.55, 0.065), Vector3(1.45, 0.42, 0.08), button_mat)
	var button_label := _ui_label(_end_panel, "RESTART", Vector3(0.0, -0.55, 0.115), 62, 0.0030, Color(0.88, 1.0, 0.92), 520.0)
	button_label.name = "RestartLabel"
	_end_button_node = Node3D.new()
	_end_button_node.name = "RestartButtonPoint"
	_end_button_node.position = Vector3(0.0, -0.55, 0.15)
	_end_panel.add_child(_end_button_node)


func _process(delta: float) -> void:
	if _phase == Rules.Phase.PLAYING:
		_elapsed += delta
		_interact_cooldown = maxf(0.0, _interact_cooldown - delta)
		if _wake_timer > 0.0:
			_wake_timer -= delta
			if _wake_timer <= 0.0 and not _creature.is_awake():
				_creature.wake(false)
				_message = "SOMETHING MOVES IN THE WEST DRAIN."
		if not _xr_active and _player.is_flat_interact_pressed() and _interact_cooldown <= 0.0:
			_flat_try_breaker()
			_interact_cooldown = 0.35
		_flicker_lamps()
		_check_out_of_world()
	else:
		_end_time += delta
		_flicker_lamps()
		if _end_button_mat != null:
			_end_button_mat.emission_energy_multiplier = 1.9 + 0.65 * sin(Time.get_ticks_msec() * 0.006)
		if not _restart_latched and _end_time > 0.75:
			if _player != null and _end_button_node != null and _player.wants_restart(_end_button_node.global_position):
				_restart_latched = true
				Sfx.play("ui_click", -4.0, 1.0)
				get_tree().reload_current_scene()
				return
	_update_status_labels()
	_update_flash(delta)


func _physics_process(_delta: float) -> void:
	if _phase == Rules.Phase.PLAYING and _player != null and _lift != null:
		if Rules.can_escape(_breaker_active, _lift.is_inside(_player.get_body_center())):
			_on_escaped()


func _flicker_lamps() -> void:
	var now := float(Time.get_ticks_msec()) * 0.001
	for entry in _lamps:
		var light: OmniLight3D = entry.get("node", null)
		if light == null or not is_instance_valid(light):
			continue
		var base_energy: float = float(entry.get("energy", 1.0))
		var phase: float = float(entry.get("phase", 0.0))
		var speed: float = float(entry.get("speed", 1.6))
		light.light_energy = base_energy * (0.84 + 0.16 * sin(now * speed + phase))


func _check_out_of_world() -> void:
	if _player == null:
		return
	if _player.global_position.y < -3.0:
		_player.teleport_to(_spawn)
		if _creature != null:
			_creature.hear_noise(_spawn, 0.35)
		_message = "THE CURRENT PULLED YOU BACK TO THE SPINE."
		_flash(0.35, Color(0.05, 0.28, 0.35), 0.65)


func _on_hand_contact(hand_pos: Vector3, hand_speed: float, trigger: float, _side: int) -> void:
	if _phase != Rules.Phase.PLAYING:
		return
	for breaker in _breakers:
		if breaker.try_hand(hand_pos, hand_speed, trigger):
			return


func _flat_try_breaker() -> void:
	var body := _player.get_body_center()
	for breaker in _breakers:
		if breaker.is_on:
			continue
		if breaker.get_interaction_point().distance_to(body) < 2.4:
			breaker.activate()
			return


func _on_breaker_activated(breaker: Breaker) -> void:
	if _phase != Rules.Phase.PLAYING:
		return
	if not Rules.activate_breaker(_breaker_active, breaker.index):
		return
	var count := Rules.breakers_on(_breaker_active)
	var point: Vector3 = breaker.get_interaction_point()
	Sfx.play_at("breaker", self, point, -1.0, 0.9 + 0.07 * count)
	_player.haptic(0.68, 0.18)
	_creature.hear_noise(point, 0.95)
	_message = "BREAKER %d LIVE  —  %d / %d" % [breaker.index + 1, count, Rules.BREAKERS_REQUIRED]
	if Rules.lift_unlocked(_breaker_active):
		_lift.set_unlocked(true)
		var lift_pos := _lift.global_position + Vector3(0.0, 1.5, 0.0)
		Sfx.play_at("lift_power", self, lift_pos, 0.0)
		_creature.hear_noise(lift_pos, 1.0)
		_message = "ALL BREAKERS LIVE  —  LIFT 03 ONLINE"
		_flash(0.3, Color(0.1, 0.55, 0.35), 0.55)
	else:
		_flash(0.22, Color(0.5, 0.32, 0.06), 0.4)


func _on_noise_made(noise_pos: Vector3, intensity: float) -> void:
	if _phase != Rules.Phase.PLAYING or _creature == null:
		return
	_creature.hear_noise(noise_pos, intensity)


func _on_captured() -> void:
	if _phase != Rules.Phase.PLAYING:
		return
	_phase = Rules.Phase.CAUGHT
	_player.freeze_player()
	Sfx.play("capture", -1.0)
	_player.haptic(0.9, 0.35)
	_flash(0.75, Color(0.48, 0.025, 0.02), 0.9)
	_message = "THE LISTENER FOUND YOU."
	_show_end_panel(false)


func _on_escaped() -> void:
	if _phase != Rules.Phase.PLAYING:
		return
	_phase = Rules.Phase.ESCAPED
	_player.freeze_player()
	_creature.stop()
	_lift.set_escaped()
	Sfx.play("escape", -1.0)
	_player.haptic(0.55, 0.25)
	_flash(0.4, Color(0.08, 0.45, 0.28), 0.65)
	_message = "PRESSURE RESTORED. THE LIFT CARRIES YOU UP."
	_show_end_panel(true)


func _show_end_panel(won: bool) -> void:
	if won:
		_end_title.text = "PRESSURE RESTORED"
		_end_title.modulate = Color(0.5, 1.0, 0.72)
		_end_body.text = "YOU ESCAPED THE PUMP ROOM\nTIME %s   //   BREAKERS 3 / 3\n\nPRESS A / X TO RESTART\nOR REACH OUT AND PULL THE TRIGGER" % _format_time(_elapsed)
	else:
		_end_title.text = "THE LISTENER FOUND YOU"
		_end_title.modulate = Color(1.0, 0.46, 0.36)
		_end_body.text = "YOUR SIGNAL GOES DEAD IN THE PUMPS\nTIME %s   //   BREAKERS %d / 3\n\nPRESS A / X TO RESTART\nOR REACH OUT AND PULL THE TRIGGER" % [_format_time(_elapsed), Rules.breakers_on(_breaker_active)]
	_end_panel.visible = true
	var cam := _player.camera
	var forward := -cam.global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.01:
		forward = -_player.global_transform.basis.z
		forward.y = 0.0
	forward = forward.normalized()
	var panel_pos := cam.global_position + forward * 1.95
	panel_pos.y = clampf(cam.global_position.y - 0.12, 1.25, 2.25)
	_end_panel.global_position = panel_pos
	var to_camera := cam.global_position - panel_pos
	to_camera.y = 0.0
	if to_camera.length() > 0.01:
		_end_panel.rotation.y = atan2(to_camera.x, to_camera.z)
	_end_time = 0.0
	_restart_latched = false
	if _hud_layer != null:
		_hud_layer.visible = not _xr_active


func _update_status_labels() -> void:
	if _player == null:
		return
	var on_count := Rules.breakers_on(_breaker_active)
	var online := _lift != null and _lift.unlocked
	_player.set_status(on_count, Rules.BREAKERS_REQUIRED, online, _elapsed)
	if _hud_label == null or _xr_active:
		return
	var objective := "WAKE 3 BREAKERS. REACH THE LIFT."
	if online:
		objective = "LIFT 03 IS ONLINE. GET INSIDE AND ESCAPE."
	if _phase == Rules.Phase.CAUGHT:
		objective = "CAPTURED. PRESS R, SPACE OR ENTER TO RESTART."
	elif _phase == Rules.Phase.ESCAPED:
		objective = "ESCAPED. PRESS R, SPACE OR ENTER TO RESTART."
	_hud_label.text = "JEX  //  ESCAPE THE PUMP ROOM\nTIME %s   BREAKERS %d/3   LIFT %s\n\n%s\n%s\n\n%s" % [
		_format_time(_elapsed),
		on_count,
		"ONLINE" if online else "LOCKED",
		objective,
		_message,
		"FLAT DEBUG: WASD move · mouse look · SPACE jump · E use breaker · R restart" if _phase == Rules.Phase.PLAYING else "FLAT DEBUG: R / SPACE / ENTER restart",
	]


func _flash(duration: float, color: Color, strength: float) -> void:
	_flash_duration = maxf(duration, 0.01)
	_flash_time = _flash_duration
	_flash_strength = strength
	_flash_color = color
	if _hud_flash != null and not _xr_active:
		_hud_flash.color = Color(color.r, color.g, color.b, 0.0)


func _update_flash(delta: float) -> void:
	if _hud_flash == null:
		return
	if _flash_time > 0.0:
		_flash_time = maxf(0.0, _flash_time - delta)
		var t := _flash_time / _flash_duration
		_hud_flash.color = Color(_flash_color.r, _flash_color.g, _flash_color.b, _flash_strength * t)
	else:
		_hud_flash.color = Color(0.0, 0.0, 0.0, 0.0)


func _format_time(seconds_value: float) -> String:
	var whole := int(seconds_value)
	return "%02d:%02d" % [whole / 60, whole % 60]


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


func _ui_box(parent: Node3D, position: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	parent.add_child(instance)
	return instance


func _ui_label(parent: Node3D, text: String, position: Vector3, font_size: int, pixel_size: float, color: Color, width: float) -> Label3D:
	var label := Label3D.new()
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
	parent.add_child(label)
	return label
