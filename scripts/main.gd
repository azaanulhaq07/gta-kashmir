extends Node3D

const PLAYER_SPEED := 7.0
const PLAYER_TURN_SPEED := 8.0

var players: Array[CharacterBody3D] = []
var active_player := 0
var camera_pivot: Node3D
var hud_label: Label
var mission_label: Label
var mission_index := 0
var mission_names := [
	"Back in Sopore",
	"Mandi Mayhem",
	"Four Routes, One Plan",
	"The Midnight Delivery",
	"Signal by the River",
	"Orchard Switchback",
	"The Sopore Showdown"
]
var move_vector := Vector2.ZERO

func _ready() -> void:
	_setup_input()
	_build_world()
	_build_players()
	_build_camera()
	_build_hud()
	_update_hud()

func _setup_input() -> void:
	_add_key_action("move_forward", KEY_W)
	_add_key_action("move_back", KEY_S)
	_add_key_action("move_left", KEY_A)
	_add_key_action("move_right", KEY_D)

func _add_key_action(action: String, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var event := InputEventKey.new()
	event.physical_keycode = key
	InputMap.action_add_event(action, event)

func _build_world() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.78, 0.84)
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_energy = 1.15
	add_child(sun)

	_make_box("Ground", Vector3(0, -0.6, 0), Vector3(230, 1, 230), Color(0.36, 0.48, 0.31))
	_make_box("Jhelum River", Vector3(-65, -0.15, 0), Vector3(22, 0.25, 220), Color(0.12, 0.36, 0.49))
	_make_box("River Road", Vector3(-45, 0.02, 0), Vector3(9, 0.12, 220), Color(0.24, 0.25, 0.25))
	_make_box("Market Road", Vector3(5, 0.02, 0), Vector3(10, 0.12, 170), Color(0.28, 0.28, 0.27))
	_make_box("Cross Street", Vector3(10, 0.03, 18), Vector3(120, 0.13, 8), Color(0.29, 0.29, 0.28))
	_make_bridge()

	for i in range(12):
		var z := -85.0 + float(i) * 15.0
		_make_building(Vector3(-30, 0, z), Vector3(12, 7 + float(i % 3), 10), Color(0.72, 0.61, 0.46))
		_make_building(Vector3(-8, 0, z + 4), Vector3(13, 8 + float(i % 2), 11), Color(0.67, 0.56, 0.45))
		_make_building(Vector3(22, 0, z - 3), Vector3(15, 6 + float(i % 4), 12), Color(0.76, 0.69, 0.56))

	for i in range(24):
		var x := 48.0 + float(i % 6) * 10.0
		var z := -88.0 + float(i / 6) * 48.0
		_make_tree(Vector3(x, 0, z))

	_make_sign(Vector3(4, 3.8, -12), "SOPORE MARKET")
	_make_sign(Vector3(-42, 3.8, 34), "JHELUM RIVERFRONT")
	_make_sign(Vector3(67, 3.8, 55), "APPLE ORCHARDS")

func _make_box(label: String, pos: Vector3, size: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = label
	body.position = pos
	var mesh := BoxMesh.new()
	mesh.size = size
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = _material(color)
	body.add_child(visual)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	add_child(body)
	return body

func _make_building(pos: Vector3, size: Vector3, color: Color) -> void:
	var body := _make_box("Town Building", pos + Vector3(0, size.y * 0.5, 0), size, color)
	var roof := MeshInstance3D.new()
	var roof_mesh := BoxMesh.new()
	roof_mesh.size = Vector3(size.x + 0.5, 0.5, size.z + 0.5)
	roof.mesh = roof_mesh
	roof.material_override = _material(color.darkened(0.25))
	roof.position = Vector3(0, size.y * 0.5 + 0.25, 0)
	body.add_child(roof)

func _make_tree(pos: Vector3) -> void:
	var trunk := MeshInstance3D.new()
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.22
	trunk_mesh.bottom_radius = 0.32
	trunk_mesh.height = 2.2
	trunk.mesh = trunk_mesh
	trunk.position = pos + Vector3(0, 1.1, 0)
	trunk.material_override = _material(Color(0.31, 0.19, 0.11))
	add_child(trunk)
	var crown := MeshInstance3D.new()
	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = 1.8
	crown_mesh.height = 3.2
	crown.mesh = crown_mesh
	crown.position = pos + Vector3(0, 3.0, 0)
	crown.material_override = _material(Color(0.22, 0.39, 0.19))
	add_child(crown)

func _make_bridge() -> void:
	_make_box("Wooden Bridge Deck", Vector3(-65, 1.2, 0), Vector3(34, 1, 7), Color(0.39, 0.27, 0.17))
	for side in [-1.0, 1.0]:
		_make_box("Bridge Rail", Vector3(-65, 2.4, side * 3), Vector3(34, 1.2, 0.35), Color(0.28, 0.19, 0.13))

func _make_sign(pos: Vector3, words: String) -> void:
	var sign := Label3D.new()
	sign.text = words
	sign.position = pos
	sign.font_size = 42
	sign.outline_size = 8
	sign.modulate = Color(1, 0.9, 0.68)
	add_child(sign)

func _build_players() -> void:
	var colors := [Color(0.18, 0.42, 0.78), Color(0.75, 0.28, 0.2), Color(0.25, 0.62, 0.38), Color(0.68, 0.52, 0.18)]
	var names := ["Brother One", "Brother Two", "Friend Three", "Friend Four"]
	for i in range(4):
		var player := CharacterBody3D.new()
		player.name = names[i]
		player.position = Vector3(-5.0 + float(i) * 2.0, 1.0, 8.0)
		var visual := MeshInstance3D.new()
		var capsule := CapsuleMesh.new()
		capsule.radius = 0.48
		capsule.height = 1.9
		visual.mesh = capsule
		visual.material_override = _material(colors[i])
		player.add_child(visual)
		var collision := CollisionShape3D.new()
		var shape := CapsuleShape3D.new()
		shape.radius = 0.48
		shape.height = 1.9
		collision.shape = shape
		player.add_child(collision)
		add_child(player)
		players.append(player)
		player.visible = i == 0

func _build_camera() -> void:
	camera_pivot = Node3D.new()
	add_child(camera_pivot)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 8, 11)
	camera.rotation_degrees = Vector3(-28, 0, 0)
	camera.fov = 72
	camera.current = true
	camera_pivot.add_child(camera)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(18, 18)
	panel.custom_minimum_size = Vector2(380, 88)
	layer.add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	hud_label = Label.new()
	column.add_child(hud_label)
	mission_label = Label.new()
	column.add_child(mission_label)

	var switch_button := Button.new()
	switch_button.text = "SWITCH CHARACTER"
	switch_button.position = Vector2(18, 122)
	switch_button.custom_minimum_size = Vector2(210, 54)
	switch_button.pressed.connect(_switch_character)
	layer.add_child(switch_button)

	var next_button := Button.new()
	next_button.text = "NEXT MISSION"
	next_button.position = Vector2(18, 184)
	next_button.custom_minimum_size = Vector2(210, 54)
	next_button.pressed.connect(_advance_mission)
	layer.add_child(next_button)

func _physics_process(delta: float) -> void:
	if players.is_empty():
		return
	var player := players[active_player]
	var input_dir := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
	)
	if input_dir.length() > 1:
		input_dir = input_dir.normalized()
	var direction := Vector3(input_dir.x, 0, input_dir.y)
	player.velocity.x = direction.x * PLAYER_SPEED
	player.velocity.z = direction.z * PLAYER_SPEED
	if direction.length() > 0.05:
		player.rotation.y = lerp_angle(player.rotation.y, atan2(direction.x, direction.z), delta * PLAYER_TURN_SPEED)
	player.velocity.y -= 20.0 * delta
	player.move_and_slide()
	camera_pivot.global_position = camera_pivot.global_position.lerp(player.global_position, delta * 5)

func _switch_character() -> void:
	var old_position := players[active_player].global_position
	players[active_player].visible = false
	active_player = (active_player + 1) % players.size()
	players[active_player].global_position = old_position
	players[active_player].visible = true
	_update_hud()

func _advance_mission() -> void:
	mission_index = (mission_index + 1) % mission_names.size()
	_update_hud()

func _update_hud() -> void:
	if hud_label:
		hud_label.text = "GTA KASHMIR  |  " + players[active_player].name
	if mission_label:
		mission_label.text = "MISSION: " + mission_names[mission_index]

func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	return material
