extends Node3D

const PLAYER_SPEED := 7.0
const PLAYER_TURN_SPEED := 8.0
const GRAVITY := 22.0

var players: Array[CharacterBody3D] = []
var active_player := 0
var camera_pivot: Node3D
var follow_camera: Camera3D
var hud_label: Label
var mission_label: Label
var hint_label: Label
var mission_index := 0
var mission_complete := false
var campaign_complete := false
var mission_time_remaining := 0.0
var last_timer_display := -1
var vehicle: CharacterBody3D
var driving := false
var vehicle_speed := 0.0
var pedestrians: Array[Node3D] = []
var pedestrian_velocities: Array[Vector3] = []
var pedestrian_arm_nodes: Array = []
var pedestrian_leg_nodes: Array = []
var pedestrian_patrol_bounds: Array[Vector2] = []
var vehicle_wheels: Array[MeshInstance3D] = []
var imported_vehicle_wheels: Array[Node3D] = []
var pickup_home_positions: Dictionary = {}
var speed_label: Label
var player_arm_nodes: Array = []
var player_leg_nodes: Array = []
var traffic_cars: Array[Node3D] = []
var traffic_speeds: Array[float] = []
var tree_instance_counter := 0
var imported_tree_count := 0
var cached_tree_scene: PackedScene
var snow_particles: GPUParticles3D
var player_animation_players: Array[AnimationPlayer] = []
var pedestrian_animation_players: Array[AnimationPlayer] = []
var animation_clock := 0.0
var last_autosave_second := -1
var apples_collected := 0
var clues_found := 0
var route_stops_found := 0
var orchard_gates_found := 0
var festival_tokens_found := 0
var pause_overlay: PanelContainer
var map_label: Label
var audio_player: AudioStreamPlayer
var ambience_player: AudioStreamPlayer
var game_paused := false
var audio_muted := false
var campaign_points := 0
var pickups_by_kind := {"apple": [], "clue": [], "route": [], "orchard": [], "festival": [], "parcel": []}
var delivery_collected := false
var reset_dialog: ConfirmationDialog
var nearby_pedestrian: Node3D
var npc_dialogue_counts: Array[int] = []
var interaction_button: Button
var save_path := "user://gta_kashmir_save.cfg"
var sprint_held := false
var touch_inputs := {"up": false, "down": false, "left": false, "right": false}
var mission_names := [
	"Whiteout Rescue",
	"Orchard Snow Run",
	"Four-Wheel Supply Route",
	"Midnight Snow Delivery",
	"Jhelum River Trail",
	"Mountain Switchback",
	"Sopore Snow Rally"
]
var mission_objectives := [
	"Drive through the whiteout and reach the stranded vehicle near the river.",
	"Take the 4x4 through snow-covered Sopore apple orchards.",
	"Visit four supply checkpoints across the snowy rural routes.",
	"Collect the emergency parcel and deliver it before the snowstorm closes the road.",
	"Follow the snowy Jhelum river trail and find the lost equipment.",
	"Climb the orchard-side mountain switchback without leaving the route.",
	"Finish the Sopore winter off-road rally."
]
var mission_positions := [
	Vector3(-48, 0, 32),
	Vector3(5, 0, -48),
	Vector3(34, 0, 25),
	Vector3(8, 0, 18),
	Vector3(-48, 0, -48),
	Vector3(148, 0, 54),
	Vector3(8, 0, 72)
]

func _ready() -> void:
	_setup_input()
	_build_world()
	_build_pedestrians()
	_build_traffic()
	_build_players()
	_build_vehicle()
	_build_mission_markers()
	_build_mission_pickups()
	_build_camera()
	_build_hud()
	_build_audio()
	_load_progress()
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
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.27, 0.34, 0.42)
	sky_material.sky_horizon_color = Color(0.66, 0.72, 0.76)
	sky_material.ground_bottom_color = Color(0.25, 0.30, 0.33)
	sky_material.ground_horizon_color = Color(0.58, 0.64, 0.68)
	var sky := Sky.new()
	sky.sky_material = sky_material
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# Cinematic winter grade: cool highlights, slightly lifted shadows and restrained saturation.
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.04
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 0.88
	env.glow_enabled = true
	env.glow_intensity = 0.28
	env.glow_strength = 0.55
	env.glow_bloom = 0.08
	env.fog_enabled = true
	env.fog_light_color = Color(0.70, 0.76, 0.80)
	env.fog_density = 0.0032
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_energy = 0.92
	sun.shadow_enabled = true
	sun.shadow_blur = 2.0
	sun.directional_shadow_max_distance = 150.0
	add_child(sun)

	# Reflection probes provide local environment reflections on wet/icy surfaces.
	_add_reflection_probe(Vector3(5, 3, 0), Vector3(48, 18, 150))
	_add_reflection_probe(Vector3(-48, 3, 0), Vector3(28, 16, 150))
	_add_reflection_probe(Vector3(112, 3, 0), Vector3(62, 20, 150))

	_build_kashmir_landscape()
	_make_box("Snow Covered Ground", Vector3(18, -0.6, 0), Vector3(360, 1, 300), Color(0.78, 0.83, 0.85))
	_make_box("Jhelum River", Vector3(-65, -0.15, 0), Vector3(22, 0.25, 220), Color(0.28, 0.43, 0.51))
	_make_box("River Road", Vector3(-45, 0.02, 0), Vector3(9, 0.12, 220), Color(0.30, 0.34, 0.37))
	_make_box("Market Road", Vector3(5, 0.02, 0), Vector3(10, 0.12, 170), Color(0.34, 0.37, 0.39))
	_make_box("Cross Street", Vector3(10, 0.03, 18), Vector3(120, 0.13, 8), Color(0.29, 0.29, 0.28))
	_make_box("South Road", Vector3(18, 0.03, 68), Vector3(115, 0.13, 8), Color(0.29, 0.29, 0.28))
	_make_bridge()
	_make_riverfront_environment()
	_make_river_lamps()

	_build_imported_buildings()
	_build_east_residential_district()

	for i in range(22):
		var x := 104.0 + float(i % 2) * 5.0
		var z := -88.0 + float(i / 2) * 16.0
		_make_tree(Vector3(x, 0, z))

	_make_market_stalls()
	_make_street_details()
	_make_road_markings()
	_make_neighbourhood_details()
	_make_orchard_rows()
	_make_street_life()
	_make_sign(Vector3(4, 3.8, -12), "SOPORE MARKET")
	_make_sign(Vector3(-42, 3.8, 34), "JHELUM RIVERFRONT")
	_make_sign(Vector3(67, 3.8, 55), "APPLE ORCHARDS")
	_make_box("Festival Square", Vector3(8, 0.08, 72), Vector3(38, 0.18, 24), Color(0.72, 0.77, 0.79))
	_build_winter_snow_cover()
	_build_winter_clouds()
	_build_snowfall()


func _add_reflection_probe(pos: Vector3, extents: Vector3) -> void:
	var probe := ReflectionProbe.new()
	probe.position = pos
	probe.size = extents
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.intensity = 0.7
	probe.max_distance = 90.0
	add_child(probe)

func _make_road_surface_material(base_color: Color) -> StandardMaterial3D:
	# Tiled procedural noise gives the compact road meshes visible packed-snow/gravel breakup.
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.075
	noise.fractal_octaves = 4
	noise.fractal_gain = 0.55
	var albedo_noise := NoiseTexture2D.new()
	albedo_noise.noise = noise
	albedo_noise.width = 256
	albedo_noise.height = 256
	albedo_noise.seamless = true
	var normal_noise := NoiseTexture2D.new()
	normal_noise.noise = noise
	normal_noise.width = 256
	normal_noise.height = 256
	normal_noise.seamless = true
	normal_noise.as_normal_map = true
	normal_noise.bump_strength = 2.0
	var rough_noise := NoiseTexture2D.new()
	var rough_source := FastNoiseLite.new()
	rough_source.noise_type = FastNoiseLite.TYPE_PERLIN
	rough_source.frequency = 0.11
	rough_noise.noise = rough_source
	rough_noise.width = 128
	rough_noise.height = 128
	rough_noise.seamless = true
	var material := StandardMaterial3D.new()
	material.albedo_color = base_color
	material.albedo_texture = albedo_noise
	material.uv1_scale = Vector3(5.0, 5.0, 1.0)
	material.normal_enabled = true
	material.normal_texture = normal_noise
	material.normal_scale = 0.28
	material.roughness = 0.82
	material.roughness_texture = rough_noise
	material.metallic = 0.04
	return material

func _build_winter_snow_cover() -> void:
	# Raised snow shoulders and drifts make the roads read as winter routes.
	for side in [-1.0, 1.0]:
		for i in range(18):
			var z := -88.0 + float(i) * 10.0
			_make_decor_box("River road snowbank", Vector3(-45.0 + side * 6.0, 0.42, z), Vector3(1.15, 0.82, 8.5), Color(0.88, 0.92, 0.94))
			_make_decor_box("Market road snowbank", Vector3(5.0 + side * 7.0, 0.34, z), Vector3(1.05, 0.68, 8.5), Color(0.86, 0.91, 0.93))
	for i in range(12):
		var z := -62.0 + float(i) * 11.0
		_make_decor_box("Orchard snow drift", Vector3(119.0, 0.38, z), Vector3(2.4, 0.72, 8.0), Color(0.89, 0.93, 0.95))
	# Snow caps on a few prominent market and riverfront rooflines.
	for x in [-14.0, 5.0, 24.0, 43.0]:
		for z in [-58.0, -20.0, 18.0, 56.0]:
			_make_decor_box("Fresh roof snow", Vector3(x, 8.35, z), Vector3(10.0, 0.18, 7.2), Color(0.91, 0.94, 0.96))

func _build_winter_clouds() -> void:
	var cloud_material := _material(Color(0.73, 0.78, 0.81))
	for i in range(9):
		var cloud := MeshInstance3D.new()
		var cloud_mesh := SphereMesh.new()
		cloud_mesh.radius = 1.0
		cloud_mesh.height = 1.0
		cloud.mesh = cloud_mesh
		cloud.position = Vector3(-150.0 + float(i) * 37.0, 33.0 + float(i % 3) * 3.0, -112.0 + float((i * 7) % 8) * 31.0)
		cloud.scale = Vector3(18.0 + float(i % 3) * 5.0, 2.8, 8.0 + float(i % 4) * 2.0)
		cloud.material_override = cloud_material
		add_child(cloud)

func _build_snowfall() -> void:
	snow_particles = GPUParticles3D.new()
	snow_particles.name = "Continuous Kashmir Snowfall"
	snow_particles.amount = 1500
	snow_particles.lifetime = 8.0
	snow_particles.preprocess = 3.0
	snow_particles.emitting = true
	snow_particles.visibility_aabb = AABB(Vector3(-42, -28, -42), Vector3(84, 58, 84))
	var process_material := ParticleProcessMaterial.new()
	process_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process_material.emission_box_extents = Vector3(38, 22, 38)
	process_material.direction = Vector3(-0.16, -1.0, 0.08)
	process_material.spread = 14.0
	process_material.gravity = Vector3(-0.12, -0.35, 0.04)
	process_material.initial_velocity_min = 2.0
	process_material.initial_velocity_max = 4.6
	process_material.scale_min = 0.035
	process_material.scale_max = 0.09
	process_material.color = Color(0.98, 0.99, 1.0, 0.94)
	snow_particles.process_material = process_material
	var flake := QuadMesh.new()
	flake.size = Vector2(0.09, 0.09)
	var flake_material := StandardMaterial3D.new()
	flake_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flake_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flake_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	flake_material.albedo_color = Color(1.0, 1.0, 1.0, 0.92)
	flake.material = flake_material
	snow_particles.draw_pass_1 = flake
	snow_particles.position = Vector3(0, 18, 0)
	add_child(snow_particles)

func _build_kashmir_landscape() -> void:
	_add_mountain_range("North snow peaks", Vector3(0, -1, -132), 300.0, 54.0, 11, 58.0, true)
	_add_mountain_range("West valley ridge", Vector3(-145, -1, 0), 250.0, 48.0, 9, 42.0, false)
	_add_mountain_range("East valley ridge", Vector3(145, -1, 0), 250.0, 48.0, 9, 46.0, true)
	_add_mountain_range("South distant ridge", Vector3(0, -1, 138), 290.0, 42.0, 10, 34.0, false)
	_add_mountain_range("North foothills", Vector3(0, -1, -112), 270.0, 32.0, 14, 13.0, false)

func _add_mountain_range(label: String, center: Vector3, span: float, depth: float, peaks: int, peak_height: float, snow: bool) -> void:
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var half := span * 0.5
	var step := span / float(peaks)
	for i in range(peaks + 1):
		var x := -half + float(i) * step
		var h := peak_height * (0.58 + 0.42 * absf(sin(float(i) * 2.31 + 0.7)))
		if i == 0 or i == peaks:
			h *= 0.45
		var wave := sin(float(i) * 1.73 + float(label.length())) * step * 0.16
		var base := vertices.size()
		vertices.append(Vector3(x, 0, depth * 0.5))
		vertices.append(Vector3(x + wave, h, 0))
		vertices.append(Vector3(x, 0, -depth * 0.5))
		var shade := 0.78 + 0.18 * absf(sin(float(i) * 1.91))
		colors.append(Color(0.20 * shade, 0.29 * shade, 0.27 * shade))
		colors.append(Color(0.62, 0.69, 0.72) if snow else Color(0.34, 0.43, 0.39))
		colors.append(Color(0.16, 0.25, 0.23))
		if i > 0:
			var a := base - 3
			indices.append_array(PackedInt32Array([a, a + 1, a + 3, a + 1, a + 4, a + 3, a + 1, a + 2, a + 4, a + 2, a + 5, a + 4]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mountain_mesh := ArrayMesh.new()
	mountain_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mountain := MeshInstance3D.new()
	mountain.name = label
	mountain.mesh = mountain_mesh
	mountain.position = center
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mountain.material_override = mat
	add_child(mountain)

func _make_street_life() -> void:
	# Lightweight visual details add depth without expensive collision bodies.
	for i in range(9):
		var z := -76.0 + float(i) * 18.0
		_make_decor_box("Riverfront bollard", Vector3(-30.0, 0.48, z), Vector3(0.42, 0.96, 0.42), Color(0.55, 0.53, 0.47))
		_make_decor_box("Market drain cover", Vector3(15.0, 0.16, z + 5.0), Vector3(1.2, 0.05, 0.65), Color(0.22, 0.23, 0.22))
	for i in range(6):
		var z := -64.0 + float(i) * 24.0
		_make_decor_box("Utility pole", Vector3(30.0, 4.2, z), Vector3(0.22, 8.4, 0.22), Color(0.28, 0.24, 0.19))
		_make_decor_box("Utility crossbar", Vector3(30.0, 7.8, z), Vector3(3.0, 0.16, 0.18), Color(0.28, 0.24, 0.19))
		_make_decor_box("Cable span", Vector3(15.0, 7.55, z + 12.0), Vector3(27.0, 0.07, 0.07), Color(0.12, 0.12, 0.12))
	for i in range(4):
		var sign := Label3D.new()
		sign.text = ["FRESH APPLES", "KASHMIRI KEHWA", "SOPORE BAZAAR", "WELCOME"][i]
		sign.position = Vector3(19.8, 3.2, -68.0 + float(i) * 38.0)
		sign.font_size = 25
		sign.outline_size = 5
		sign.modulate = Color(1.0, 0.88, 0.65)
		add_child(sign)
	for i in range(5):
		var planter_pos := Vector3(-26.0, 0.18, -58.0 + float(i) * 25.0)
		_make_decor_box("Promenade planter", planter_pos, Vector3(2.0, 0.36, 1.25), Color(0.39, 0.29, 0.2))
		var shrub := MeshInstance3D.new()
		var shrub_mesh := SphereMesh.new()
		shrub_mesh.radius = 0.72
		shrub_mesh.height = 1.0
		shrub.mesh = shrub_mesh
		shrub.position = planter_pos + Vector3(0, 0.75, 0)
		shrub.material_override = _material(Color(0.2, 0.38, 0.2))
		add_child(shrub)

func _make_decor_box(label_text: String, pos: Vector3, size: Vector3, color: Color) -> void:
	var visual := MeshInstance3D.new()
	visual.name = label_text
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	visual.position = pos
	visual.material_override = _material(color)
	add_child(visual)

func _make_box(label: String, pos: Vector3, size: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = label
	body.position = pos
	var mesh := BoxMesh.new()
	mesh.size = size
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	if label.to_lower().contains("road") or label.to_lower().contains("street"):
		visual.material_override = _make_road_surface_material(color)
	else:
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
	var body := _make_box("Sopore Shop or House", pos + Vector3(0, size.y * 0.5, 0), size, color)
	var roof := MeshInstance3D.new()
	var roof_mesh := BoxMesh.new()
	roof_mesh.size = Vector3(size.x + 0.5, 0.5, size.z + 0.5)
	roof.mesh = roof_mesh
	roof.material_override = _material(color.darkened(0.25))
	roof.position = Vector3(0, size.y * 0.5 + 0.25, 0)
	body.add_child(roof)
	# A contrasting front panel gives the simple buildings visible shopfronts.
	var front := MeshInstance3D.new()
	var front_mesh := BoxMesh.new()
	front_mesh.size = Vector3(size.x * 0.42, size.y * 0.48, 0.12)
	front.mesh = front_mesh
	front.material_override = _material(Color(0.28, 0.22, 0.17))
	front.position = Vector3(0, -size.y * 0.08, size.z * 0.5 + 0.07)
	body.add_child(front)

	var glass_material := _material(Color(0.18, 0.34, 0.42))
	for side in [-1.0, 1.0]:
		var window := MeshInstance3D.new()
		var window_mesh := BoxMesh.new()
		window_mesh.size = Vector3(1.65, 1.35, 0.16)
		window.mesh = window_mesh
		window.position = Vector3(side * size.x * 0.27, 2.75 - size.y * 0.5, size.z * 0.5 + 0.18)
		window.material_override = glass_material
		body.add_child(window)

	var door := MeshInstance3D.new()
	var door_mesh := BoxMesh.new()
	door_mesh.size = Vector3(1.25, 2.35, 0.18)
	door.mesh = door_mesh
	door.position = Vector3(0, 1.2 - size.y * 0.5, size.z * 0.5 + 0.2)
	door.material_override = _material(Color(0.28, 0.16, 0.09))
	body.add_child(door)

	if size.y >= 8.0:
		var balcony := MeshInstance3D.new()
		var balcony_mesh := BoxMesh.new()
		balcony_mesh.size = Vector3(size.x * 0.68, 0.18, 1.15)
		balcony.mesh = balcony_mesh
		balcony.position = Vector3(0, 3.4 - size.y * 0.5, size.z * 0.5 + 0.62)
		balcony.material_override = _material(Color(0.48, 0.43, 0.35))
		body.add_child(balcony)
		var balcony_rail := MeshInstance3D.new()
		var rail_mesh := BoxMesh.new()
		rail_mesh.size = Vector3(size.x * 0.68, 0.55, 0.12)
		balcony_rail.mesh = rail_mesh
		balcony_rail.position = balcony.position + Vector3(0, 0.35, 0.5)
		balcony_rail.material_override = _material(Color(0.34, 0.3, 0.25))
		body.add_child(balcony_rail)

	# A readable shop sign and striped canopy make each frontage feel occupied.
	var shop_names := ["KASHMIR GENERAL STORE", "SOPORE FRUIT HOUSE", "RIVER VIEW CAFE", "HANDLOOM & CRAFT", "FRESH PRODUCE", "TEA CORNER"]
	var shop_sign := Label3D.new()
	shop_sign.text = shop_names[abs(int(pos.z * 10.0) + int(pos.x * 3.0)) % shop_names.size()]
	shop_sign.position = Vector3(0, size.y * 0.5 - 1.0, size.z * 0.5 + 0.24)
	shop_sign.font_size = 18
	shop_sign.outline_size = 5
	shop_sign.modulate = Color(1.0, 0.88, 0.62)
	body.add_child(shop_sign)
	var canopy := MeshInstance3D.new()
	var canopy_mesh := BoxMesh.new()
	canopy_mesh.size = Vector3(size.x * 0.82, 0.22, 1.35)
	canopy.mesh = canopy_mesh
	canopy.position = Vector3(0, 2.0 - size.y * 0.5, size.z * 0.5 + 0.78)
	canopy.material_override = _material(Color(0.55, 0.2 + float(abs(int(pos.z)) % 3) * 0.08, 0.14))
	body.add_child(canopy)
	# Roof parapets add a distinct skyline to the market blocks.
	for edge in [-1.0, 1.0]:
		var parapet := MeshInstance3D.new()
		var parapet_mesh := BoxMesh.new()
		parapet_mesh.size = Vector3(size.x + 0.35, 0.72, 0.2)
		parapet.mesh = parapet_mesh
		parapet.position = Vector3(0, size.y * 0.5 + 0.48, edge * (size.z * 0.5))
		parapet.material_override = _material(color.darkened(0.18))
		body.add_child(parapet)

func _make_road_markings() -> void:
	# Crosswalks, lane edges and pedestrian refuge islands make the street grid legible.
	for crossing_z in [18.0, 68.0]:
		for stripe in range(7):
			_make_decor_box("Crosswalk stripe", Vector3(-8.0 + float(stripe) * 4.1, 0.14, crossing_z), Vector3(1.9, 0.035, 0.72), Color(0.83, 0.82, 0.74))
	for i in range(16):
		var z := -86.0 + float(i) * 11.2
		_make_decor_box("Market lane dash", Vector3(5.0, 0.145, z), Vector3(0.16, 0.035, 3.8), Color(0.92, 0.82, 0.58))
		_make_decor_box("River road edge", Vector3(-40.2, 0.14, z), Vector3(0.12, 0.03, 4.0), Color(0.78, 0.76, 0.67))
		_make_decor_box("Market road edge", Vector3(10.1, 0.14, z), Vector3(0.12, 0.03, 4.0), Color(0.78, 0.76, 0.67))
	for side in [-1.0, 1.0]:
		_make_decor_box("Raised sidewalk", Vector3(-34.0, 0.12, 0.0), Vector3(2.2, 0.2, 208.0), Color(0.48, 0.46, 0.4))
		_make_decor_box("Market sidewalk", Vector3(15.0, 0.12, side * 48.0), Vector3(3.0, 0.2, 54.0), Color(0.5, 0.47, 0.4))

func _make_neighbourhood_details() -> void:
	# Small street-level objects give the market and riverfront more scale.
	for i in range(8):
		var z := -70.0 + float(i) * 19.0
		var bin := MeshInstance3D.new()
		var bin_mesh := CylinderMesh.new()
		bin_mesh.top_radius = 0.38
		bin_mesh.bottom_radius = 0.32
		bin_mesh.height = 0.9
		bin.mesh = bin_mesh
		bin.position = Vector3(18.0, 0.55, z)
		bin.material_override = _material(Color(0.24, 0.32, 0.29))
		add_child(bin)
		_make_decor_box("Street bench seat", Vector3(-28.0, 0.65, z + 5.0), Vector3(2.5, 0.16, 0.62), Color(0.38, 0.24, 0.14))
		for leg_x in [-1.0, 1.0]:
			_make_decor_box("Street bench support", Vector3(-28.0 + leg_x * 0.9, 0.36, z + 5.0), Vector3(0.12, 0.58, 0.5), Color(0.18, 0.18, 0.17))
	for i in range(5):
		var z := -60.0 + float(i) * 28.0
		_make_decor_box("River railing top", Vector3(-31.5, 1.35, z), Vector3(0.18, 0.18, 24.0), Color(0.25, 0.27, 0.26))
		for post in range(9):
			_make_decor_box("River railing post", Vector3(-31.5, 0.72, z - 11.0 + float(post) * 2.75), Vector3(0.14, 1.35, 0.14), Color(0.28, 0.29, 0.27))

func _make_street_details() -> void:
	for i in range(12):
		var z := -82.0 + float(i) * 14.0
		_make_box("Market paving", Vector3(13.0, 0.09, z), Vector3(2.2, 0.12, 7.0), Color(0.48, 0.43, 0.35))
		_make_box("Shop awning", Vector3(22.0, 4.1, z - 2.0), Vector3(5.8, 0.22, 2.0), Color(0.62, 0.25 + float(i % 3) * 0.08, 0.16))
	for i in range(8):
		var z := -68.0 + float(i) * 18.0
		_make_box("River promenade bench", Vector3(-35.0, 0.55, z), Vector3(2.8, 0.18, 0.7), Color(0.36, 0.23, 0.14))
		_make_box("Bench legs", Vector3(-35.0, 0.28, z), Vector3(0.18, 0.55, 0.7), Color(0.22, 0.18, 0.14))
	for i in range(10):
		var z := -78.0 + float(i) * 16.0
		_make_box("Road centre dash", Vector3(5.0, 0.12, z), Vector3(0.18, 0.025, 5.0), Color(0.86, 0.78, 0.54))

func _make_orchard_rows() -> void:
	# Move the apple farms clear of the residential blocks and give them a
	# dedicated approach road, field boundaries and a larger rural footprint.
	_make_box("Apple orchard access road", Vector3(111, 0.025, 4), Vector3(8.0, 0.14, 156), Color(0.29, 0.28, 0.24))
	_make_box("Orchard drainage channel", Vector3(117, 0.10, 4), Vector3(0.65, 0.18, 145), Color(0.20, 0.34, 0.31))
	for edge_x in [122.0, 180.0]:
		_make_decor_box("Orchard boundary rail", Vector3(edge_x, 0.75, 4), Vector3(0.16, 1.5, 140), Color(0.30, 0.22, 0.14))
		for post in range(29):
			_make_decor_box("Orchard fence post", Vector3(edge_x, 0.8, -65.0 + float(post) * 5.0), Vector3(0.24, 1.6, 0.24), Color(0.34, 0.25, 0.16))
	for edge_z in [-66.0, 74.0]:
		_make_decor_box("Orchard end fence", Vector3(151, 0.75, edge_z), Vector3(58, 1.5, 0.16), Color(0.30, 0.22, 0.14))
	for row in range(4):
		for col in range(7):
			var pos := Vector3(130.0 + float(row) * 13.0, 0.0, -48.0 + float(col) * 15.0)
			_make_tree(pos)
			for j in range(4):
				var apple := MeshInstance3D.new()
				var mesh := SphereMesh.new()
				mesh.radius = 0.16
				mesh.height = 0.3
				apple.mesh = mesh
				apple.position = pos + Vector3(-0.65 + float(j) * 0.42, 3.0 + float(j % 2) * 0.35, 0.18)
				apple.material_override = _material(Color(0.72, 0.16, 0.12) if j % 2 == 0 else Color(0.78, 0.55, 0.16))
				add_child(apple)
	_make_sign(Vector3(151, 3.5, -75), "SOPORE APPLE ORCHARDS")

func _make_tree(pos: Vector3) -> void:
	# Mix the supplied CC0 woodland model into the orchard and town tree line.
	# Keep procedural trees as a fallback and as a low-cost visual variation.
	tree_instance_counter += 1
	if tree_instance_counter % 6 == 0:
		if cached_tree_scene == null:
			cached_tree_scene = load("res://assets/3d/vegetation/woodland_trees.glb") as PackedScene
		if cached_tree_scene != null:
			var imported_tree := cached_tree_scene.instantiate() as Node3D
			if imported_tree != null:
				imported_tree.name = "Imported Woodland Tree"
				imported_tree.position = pos
				imported_tree.scale = Vector3(0.7, 0.7, 0.7)
				imported_tree.rotation.y = float(tree_instance_counter % 4) * PI * 0.5
				add_child(imported_tree)
				imported_tree_count += 1
				return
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
	# Keep a simple collision deck for reliable mobile physics, but render the
	# licensed bridge asset so the river crossing is not just stacked boxes.
	var deck := _make_box("Bridge Deck Collision", Vector3(-65, 1.2, 0), Vector3(34, 1, 7), Color(0.39, 0.27, 0.17))
	var deck_visual := deck.get_child(0) as MeshInstance3D
	if deck_visual:
		deck_visual.visible = false
	var bridge_scene: PackedScene = load("res://assets/3d/structures/bridge.glb") as PackedScene
	if bridge_scene != null:
		var bridge_visual := bridge_scene.instantiate() as Node3D
		if bridge_visual != null:
			bridge_visual.name = "Imported River Bridge"
			bridge_visual.position = Vector3(-65, 0.7, 0)
			bridge_visual.scale = Vector3(1.0, 1.0, 1.0)
			add_child(bridge_visual)
	for side in [-1.0, 1.0]:
		_make_box("Bridge Rail", Vector3(-65, 2.4, side * 3), Vector3(34, 1.2, 0.35), Color(0.28, 0.19, 0.13))

func _make_market_stalls() -> void:
	var market_scene: PackedScene = load("res://assets/3d/shops/market_stalls.glb") as PackedScene
	var imported_stalls := false
	if market_scene != null:
		var market_visual := market_scene.instantiate() as Node3D
		if market_visual != null:
			market_visual.position = Vector3(-2.0, 0.0, -22.0)
			market_visual.scale = Vector3(1.5, 1.5, 1.5)
			add_child(market_visual)
			imported_stalls = true
	# Procedural counters are a fallback only; don't stack them on top of the GLB.
	if not imported_stalls:
		for i in range(5):
			var stall_pos := Vector3(-2.0 + float(i) * 5.0, 0, -4)
			_make_box("Market Stall Counter", stall_pos + Vector3(0, 0.65, 0), Vector3(3.8, 1.3, 2.0), Color(0.48, 0.29, 0.16))
			_make_box("Market Stall Canopy", stall_pos + Vector3(0, 2.0, 0), Vector3(4.2, 0.25, 2.5), [Color(0.68, 0.2, 0.16), Color(0.2, 0.42, 0.32), Color(0.78, 0.62, 0.25)][i % 3])

	for i in range(3):
		var crate := MeshInstance3D.new()
		var crate_mesh := BoxMesh.new()
		crate_mesh.size = Vector3(1.5, 0.8, 1.2)
		crate.mesh = crate_mesh
		crate.position = Vector3(2.0 + float(i) * 2.1, 0.5, 2.8)
		crate.material_override = _material(Color(0.42, 0.27, 0.14))
		add_child(crate)
		for j in range(5):
			var apple := MeshInstance3D.new()
			var apple_mesh := SphereMesh.new()
			apple_mesh.radius = 0.22
			apple_mesh.height = 0.42
			apple.mesh = apple_mesh
			apple.position = crate.position + Vector3(-0.5 + float(j % 3) * 0.45, 0.5, -0.25 + float(j / 3) * 0.42)
			apple.material_override = _material(Color(0.72, 0.16 + float(j % 2) * 0.25, 0.12))
			add_child(apple)


func _make_riverfront_environment() -> void:
	# A layered stone river edge and promenade replace the abrupt slab-like river boundary.
	var stone := _material(Color(0.39, 0.40, 0.36))
	var stone_light := _material(Color(0.53, 0.52, 0.46))
	var path_material := _material(Color(0.48, 0.46, 0.40))
	var dark_stone := _material(Color(0.27, 0.30, 0.29))
	for side in [-1.0, 1.0]:
		var edge_x: float = -65.0 + float(side) * 11.0
		# Continuous retaining wall, capstones and a broad pedestrian promenade.
		var wall := MeshInstance3D.new()
		wall.name = "Jhelum stone retaining wall"
		var wall_mesh := BoxMesh.new()
		wall_mesh.size = Vector3(0.9, 1.35, 214.0)
		wall.mesh = wall_mesh
		wall.position = Vector3(edge_x, 0.48, 0)
		wall.material_override = stone
		add_child(wall)
		var cap := MeshInstance3D.new()
		var cap_mesh := BoxMesh.new()
		cap_mesh.size = Vector3(1.35, 0.22, 216.0)
		cap.mesh = cap_mesh
		cap.position = Vector3(edge_x, 1.22, 0)
		cap.material_override = stone_light
		add_child(cap)
		var promenade_x: float = edge_x + float(side) * 2.1
		var promenade := MeshInstance3D.new()
		promenade.name = "Riverfront stone promenade"
		var promenade_mesh := BoxMesh.new()
		promenade_mesh.size = Vector3(3.3, 0.16, 216.0)
		promenade.mesh = promenade_mesh
		promenade.position = Vector3(promenade_x, 0.12, 0)
		promenade.material_override = path_material
		add_child(promenade)
		# Expansion joints and occasional darker stone panels add scale to the path.
		for i in range(22):
			var z := -103.0 + float(i) * 9.8
			var joint := MeshInstance3D.new()
			var joint_mesh := BoxMesh.new()
			joint_mesh.size = Vector3(3.1, 0.025, 0.10)
			joint.mesh = joint_mesh
			joint.position = Vector3(promenade_x, 0.215, z)
			joint.material_override = dark_stone
			add_child(joint)
		# Regular stone bollards protect the walking edge without blocking the view.
		for i in range(18):
			var z := -96.0 + float(i) * 11.3
			var bollard := MeshInstance3D.new()
			var bollard_mesh := CylinderMesh.new()
			bollard_mesh.top_radius = 0.13
			bollard_mesh.bottom_radius = 0.17
			bollard_mesh.height = 0.85
			bollard.mesh = bollard_mesh
			bollard.position = Vector3(edge_x + side * 0.95, 0.52, z)
			bollard.material_override = dark_stone
			add_child(bollard)
	# Low water highlights create a little surface variation without expensive particles.
	for i in range(26):
		var ripple := MeshInstance3D.new()
		var ripple_mesh := BoxMesh.new()
		ripple_mesh.size = Vector3(1.8 + float(i % 4) * 0.65, 0.018, 0.12)
		ripple.mesh = ripple_mesh
		ripple.position = Vector3(-74.0 + float(i % 7) * 2.7, 0.015, -94.0 + float(i) * 7.4)
		ripple.material_override = _material(Color(0.34, 0.56, 0.62, 0.62))
		add_child(ripple)

func _make_river_lamps() -> void:
	for i in range(10):
		var z := -82.0 + float(i) * 18.0
		var pole := MeshInstance3D.new()
		var pole_mesh := CylinderMesh.new()
		pole_mesh.top_radius = 0.06
		pole_mesh.bottom_radius = 0.1
		pole_mesh.height = 4.5
		pole.mesh = pole_mesh
		pole.position = Vector3(-39, 2.25, z)
		pole.material_override = _material(Color(0.18, 0.18, 0.17))
		add_child(pole)
		var lamp := MeshInstance3D.new()
		var lamp_mesh := SphereMesh.new()
		lamp_mesh.radius = 0.28
		lamp_mesh.height = 0.5
		lamp.mesh = lamp_mesh
		lamp.position = Vector3(-39, 4.55, z)
		lamp.material_override = _material(Color(1.0, 0.82, 0.48))
		add_child(lamp)

func _make_sign(pos: Vector3, words: String) -> void:
	var sign := Label3D.new()
	sign.text = words
	sign.position = pos
	sign.font_size = 42
	sign.outline_size = 8
	sign.modulate = Color(1, 0.9, 0.68)
	add_child(sign)

func _find_animation_player(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root as AnimationPlayer
	for child in root.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null

func _play_character_animation(anim_player: AnimationPlayer, wanted: String) -> void:
	if anim_player == null:
		return
	var names := anim_player.get_animation_list()
	var selected := ""
	for candidate in names:
		if String(candidate).to_lower().contains(wanted):
			selected = String(candidate)
			break
	if selected.is_empty() and wanted == "run":
		for candidate in names:
			if String(candidate).to_lower().contains("walk"):
				selected = String(candidate)
				break
	if selected.is_empty():
		for candidate in names:
			if String(candidate).to_lower() != "reset":
				selected = String(candidate)
				break
	if selected.is_empty():
		return
	var clip := anim_player.get_animation(selected)
	if clip != null:
		clip.loop_mode = Animation.LOOP_LINEAR
	if anim_player.current_animation != selected:
		anim_player.play(selected)

func _build_players() -> void:
	var model_paths := [
		"res://assets/characters/player_1.glb",
		"res://assets/characters/player_2.glb",
		"res://assets/characters/player_3.glb",
		"res://assets/characters/player_4.glb"
	]
	var jacket_colors := [Color(0.18, 0.42, 0.78), Color(0.75, 0.28, 0.2), Color(0.25, 0.62, 0.38), Color(0.68, 0.52, 0.18)]
	var names := ["Ayaan (Brother)", "Danish (Brother)", "Sameer (Friend)", "Rafi (Friend)"]
	for i in range(4):
		var player := CharacterBody3D.new()
		player.name = names[i]
		player.position = Vector3(-3.0 + float(i) * 2.0, 0.05, 8.0)
		var character_arms: Array[MeshInstance3D] = []
		var character_legs: Array[MeshInstance3D] = []
		var body_visual := MeshInstance3D.new()
		var body_mesh := CapsuleMesh.new()
		body_mesh.radius = 0.39
		body_mesh.height = 1.45
		body_visual.mesh = body_mesh
		body_visual.position.y = 0.95
		body_visual.material_override = _material(jacket_colors[i])
		player.add_child(body_visual)
		# Simple layered limbs give each friend a readable human silhouette.
		for side in [-1.0, 1.0]:
			var arm := MeshInstance3D.new()
			var arm_mesh := CapsuleMesh.new()
			arm_mesh.radius = 0.13
			arm_mesh.height = 0.82
			arm.mesh = arm_mesh
			arm.position = Vector3(side * 0.43, 1.02, 0)
			arm.rotation_degrees.z = side * -12.0
			arm.material_override = _material(jacket_colors[i].darkened(0.12))
			player.add_child(arm)
			character_arms.append(arm)
			var leg := MeshInstance3D.new()
			var leg_mesh := CapsuleMesh.new()
			leg_mesh.radius = 0.16
			leg_mesh.height = 0.72
			leg.mesh = leg_mesh
			leg.position = Vector3(side * 0.19, 0.35, 0)
			leg.material_override = _material(Color(0.16, 0.19, 0.23))
			player.add_child(leg)
			character_legs.append(leg)
			var shoe := MeshInstance3D.new()
			var shoe_mesh := BoxMesh.new()
			shoe_mesh.size = Vector3(0.34, 0.16, 0.48)
			shoe.mesh = shoe_mesh
			shoe.position = Vector3(side * 0.19, 0.09, -0.06)
			shoe.material_override = _material(Color(0.08, 0.08, 0.09))
			player.add_child(shoe)

		var head := MeshInstance3D.new()
		var head_mesh := SphereMesh.new()
		head_mesh.radius = 0.25
		head_mesh.height = 0.5
		head.mesh = head_mesh
		head.position = Vector3(0, 1.82, 0)
		head.material_override = _material(Color(0.68, 0.48, 0.34))
		player.add_child(head)
		var hair := MeshInstance3D.new()
		var hair_mesh := SphereMesh.new()
		hair_mesh.radius = 0.255
		hair_mesh.height = 0.24
		hair.mesh = hair_mesh
		hair.position = Vector3(0, 2.01, 0.015)
		hair.material_override = _material(Color(0.12 + float(i) * 0.025, 0.09, 0.07))
		player.add_child(hair)
		for eye_side in [-1.0, 1.0]:
			var eye := MeshInstance3D.new()
			var eye_mesh := SphereMesh.new()
			eye_mesh.radius = 0.035
			eye_mesh.height = 0.07
			eye.mesh = eye_mesh
			eye.position = Vector3(eye_side * 0.095, 1.86, -0.218)
			eye.material_override = _material(Color(0.08, 0.07, 0.06))
			player.add_child(eye)

		var collision := CollisionShape3D.new()
		var shape := CapsuleShape3D.new()
		shape.radius = 0.4
		shape.height = 1.85
		collision.shape = shape
		collision.position.y = 0.92
		player.add_child(collision)
		var model_scene: PackedScene = load(model_paths[i]) as PackedScene
		var model_animator: AnimationPlayer = null
		if model_scene != null:
			var model := model_scene.instantiate() as Node3D
			if model != null:
				model.name = "Rigged Friend Model"
				model.scale = Vector3.ONE
				for visual_child in player.get_children():
					if visual_child is MeshInstance3D:
						visual_child.visible = false
				player.add_child(model)
				model_animator = _find_animation_player(model)
				_play_character_animation(model_animator, "idle")
		player_animation_players.append(model_animator)
		add_child(player)
		players.append(player)
		player_arm_nodes.append(character_arms)
		player_leg_nodes.append(character_legs)
		player.visible = i == 0

func _build_pedestrians() -> void:
	var npc_model_paths := [
		"res://assets/characters/town_npc_1.glb",
		"res://assets/characters/town_npc_2.glb",
		"res://assets/characters/town_npc_3.glb",
		"res://assets/characters/town_npc_4.glb"
	]
	var positions := [
		Vector3(-2, 0.05, 12), Vector3(12, 0.05, 9),
		Vector3(24, 0.05, 15), Vector3(-12, 0.05, -12),
		Vector3(-42, 0.05, 20), Vector3(-40, 0.05, -20),
		Vector3(18, 0.05, 42), Vector3(32, 0.05, 42)
	]
	var colors := [
		Color(0.72, 0.31, 0.19), Color(0.22, 0.42, 0.62),
		Color(0.32, 0.55, 0.34), Color(0.72, 0.58, 0.25)
	]
	for i in range(positions.size()):
		var person := Node3D.new()
		person.name = "Town Pedestrian %02d" % (i + 1)
		person.position = positions[i]
		var body := MeshInstance3D.new()
		var body_mesh := CapsuleMesh.new()
		body_mesh.radius = 0.32
		body_mesh.height = 1.25
		body.mesh = body_mesh
		body.position.y = 0.82
		body.material_override = _material(colors[i % colors.size()])
		person.add_child(body)
		var head := MeshInstance3D.new()
		var head_mesh := SphereMesh.new()
		head_mesh.radius = 0.22
		head_mesh.height = 0.44
		head.mesh = head_mesh
		head.position.y = 1.65
		head.material_override = _material(Color(0.68, 0.48, 0.34))
		person.add_child(head)
		var npc_arms: Array[MeshInstance3D] = []
		var npc_legs: Array[MeshInstance3D] = []
		for side in [-1.0, 1.0]:
			var arm := MeshInstance3D.new()
			var arm_mesh := CapsuleMesh.new()
			arm_mesh.radius = 0.105
			arm_mesh.height = 0.72
			arm.mesh = arm_mesh
			arm.position = Vector3(side * 0.34, 0.82, 0)
			arm.material_override = _material(colors[i % colors.size()].darkened(0.1))
			person.add_child(arm)
			npc_arms.append(arm)
			var leg := MeshInstance3D.new()
			var leg_mesh := CapsuleMesh.new()
			leg_mesh.radius = 0.13
			leg_mesh.height = 0.62
			leg.mesh = leg_mesh
			leg.position = Vector3(side * 0.15, 0.28, 0)
			leg.material_override = _material(Color(0.16, 0.18, 0.2))
			person.add_child(leg)
			npc_legs.append(leg)
		var npc_animator: AnimationPlayer = null
		var npc_scene: PackedScene = load(npc_model_paths[i % npc_model_paths.size()]) as PackedScene
		if npc_scene != null:
			var npc_model := npc_scene.instantiate() as Node3D
			if npc_model != null:
				npc_model.name = "Rigged Townsperson Model"
				npc_model.scale = Vector3.ONE
				for visual_child in person.get_children():
					if visual_child is MeshInstance3D:
						visual_child.visible = false
				person.add_child(npc_model)
				npc_animator = _find_animation_player(npc_model)
				_play_character_animation(npc_animator, "idle")
		add_child(person)
		pedestrian_animation_players.append(npc_animator)
		pedestrian_arm_nodes.append(npc_arms)
		pedestrian_leg_nodes.append(npc_legs)
		pedestrians.append(person)
		npc_dialogue_counts.append(0)
		var speed := 0.55 if i % 2 == 0 else -0.55
		pedestrian_velocities.append(Vector3(speed, 0, 0))
		pedestrian_patrol_bounds.append(Vector2(positions[i].x - 5.0, positions[i].x + 5.0))

func _process(delta: float) -> void:
	if map_label and not game_paused:
		var target: Vector3 = mission_positions[mission_index] if not campaign_complete else players[active_player].global_position
		if mission_index == 3 and not delivery_collected:
			target = Vector3(5, 0, -48)
		var current: Vector3 = vehicle.global_position if driving else players[active_player].global_position
		var offset: Vector3 = target - current
		map_label.text = "OBJECTIVE  %s  |  %dm" % [_zone_name(target), int(Vector2(offset.x, offset.z).length())]
	animation_clock += delta
	if snow_particles != null and camera_pivot != null:
		snow_particles.global_position = camera_pivot.global_position + Vector3(0, 18, 0)
	_update_nearby_pedestrian()
	for kind in pickups_by_kind:
		for pickup in pickups_by_kind[kind]:
			if is_instance_valid(pickup):
				var visual: MeshInstance3D = pickup.get_meta("visual_node")
				visual.rotation.y += delta * 1.4
				visual.position.y = 0.12 * sin(animation_clock * 2.2 + float(pickup.get_instance_id() % 17))
	if not driving and speed_label:
		speed_label.text = "WALK  %02d" % int(players[active_player].velocity.length() * 3.0)
	elif driving and speed_label:
		speed_label.text = "DRIVE  %02d km/h" % int(vehicle_speed * 3.6)
	for i in range(players.size()):
		var moving := players[i].velocity.length() > 0.8 and players[i].visible
		if i < player_animation_players.size() and player_animation_players[i] != null:
			var wanted_animation := "run" if moving and sprint_held else ("walk" if moving else "idle")
			_play_character_animation(player_animation_players[i], wanted_animation)
		var swing := sin(animation_clock * (11.0 if sprint_held else 8.0)) * (0.48 if moving else 0.025)
		for j in range(2):
			player_arm_nodes[i][j].rotation.x = -swing if j == 0 else swing
			player_leg_nodes[i][j].rotation.x = swing if j == 0 else -swing
	for i in range(pedestrians.size()):
		var npc_swing := sin(animation_clock * 5.5 + float(i)) * 0.18
		for j in range(2):
			pedestrian_arm_nodes[i][j].rotation.x = npc_swing if j == 0 else -npc_swing
			pedestrian_leg_nodes[i][j].rotation.x = -npc_swing if j == 0 else npc_swing
	if driving:
		for wheel in vehicle_wheels:
			wheel.rotation.x += vehicle_speed * delta * 1.8
		for wheel in imported_vehicle_wheels:
			if is_instance_valid(wheel):
				wheel.rotation.x += vehicle_speed * delta * 1.8
	for i in range(pedestrians.size()):
		var person := pedestrians[i]
		var velocity := pedestrian_velocities[i]
		if i < pedestrian_animation_players.size() and pedestrian_animation_players[i] != null:
			_play_character_animation(pedestrian_animation_players[i], "walk")
		person.position += velocity * delta
		var patrol := pedestrian_patrol_bounds[i]
		if person.position.x > patrol.y or person.position.x < patrol.x:
			pedestrian_velocities[i] = Vector3(-velocity.x, 0, 0)
			person.rotation.y = PI if velocity.x > 0 else 0.0

func _build_traffic() -> void:
	# Moving physics bodies make traffic part of the road space, not just scenery.
	var traffic_specs := [
		[3.0, -72.0, 8.0, "car"],
		[7.0, 18.0, -6.5, "taxi"],
		[3.0, 62.0, 7.2, "taxi"],
		[7.0, -42.0, -7.5, "car"]
	]
	for spec in traffic_specs:
		var traffic := AnimatableBody3D.new()
		traffic.name = "Town Traffic Vehicle"
		traffic.sync_to_physics = true
		traffic.position = Vector3(spec[0], 0.05, spec[1])
		if float(spec[2]) > 0.0:
			traffic.rotation.y = PI
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.9, 1.25, 3.8)
		collision.shape = shape
		collision.position.y = 0.72
		traffic.add_child(collision)
		var asset_path := "res://assets/3d/vehicles/car.glb" if spec[3] == "car" else "res://assets/3d/vehicles/taxi.glb"
		var packed: PackedScene = load(asset_path) as PackedScene
		if packed != null:
			var visual := packed.instantiate() as Node3D
			if visual != null:
				visual.scale = Vector3.ONE
				traffic.add_child(visual)
		add_child(traffic)
		traffic_cars.append(traffic)
		traffic_speeds.append(spec[2])

func _build_imported_buildings() -> void:
	# Real reusable GLB buildings replace the former box-only skyline.
	var asset_paths := [
		"res://assets/3d/shops/shop_simple.glb",
		"res://assets/3d/shops/shop_corner.glb",
		"res://assets/3d/houses/house_simple.glb",
		"res://assets/3d/houses/house_two_storey.glb"
	]
	for i in range(12):
		var z := -85.0 + float(i) * 15.0
		var placements := [
			[Vector3(-30, 0, z), i % 4],
			[Vector3(-8, 0, z + 4), (i + 1) % 4],
			[Vector3(22, 0, z - 3), (i + 2) % 4]
		]
		for placement in placements:
			var asset_index: int = int(placement[1])
			var packed: PackedScene = load(asset_paths[asset_index]) as PackedScene
			if packed == null:
				continue
			var building := packed.instantiate() as Node3D
			if building == null:
				continue
			building.position = placement[0]
			building.scale = Vector3(4.5, 4.5, 4.5)
			building.rotation.y = float((i + asset_index) % 4) * PI * 0.5
			add_child(building)
			_dress_kashmiri_facade(building, i, asset_index)
			# The imported building meshes are visual-only GLBs. Add a lightweight
			# collision footprint so players and vehicles cannot pass through them.
			var building_collision := StaticBody3D.new()
			building_collision.name = "Building Collision"
			building_collision.position = placement[0] + Vector3(0, 3.5, 0)
			var building_shape := CollisionShape3D.new()
			var footprint := BoxShape3D.new()
			footprint.size = Vector3(10.0, 7.0, 10.0)
			building_shape.shape = footprint
			building_collision.add_child(building_shape)
			add_child(building_collision)



func _build_east_residential_district() -> void:
	# A second neighbourhood gives Sopore a connected town edge beyond the bazaar.
	_make_box("East residential avenue", Vector3(72, 0.025, 0), Vector3(8.5, 0.14, 178), Color(0.25, 0.26, 0.25))
	for i in range(5):
		var z := -72.0 + float(i) * 36.0
		_make_box("Residential cross street", Vector3(72, 0.03, z), Vector3(68, 0.14, 6.5), Color(0.28, 0.28, 0.27))
		_make_box("Residential pavement west", Vector3(64.5, 0.10, z), Vector3(2.0, 0.18, 6.5), Color(0.48, 0.46, 0.39))
		_make_box("Residential pavement east", Vector3(79.5, 0.10, z), Vector3(2.0, 0.18, 6.5), Color(0.48, 0.46, 0.39))
	var house_paths := [
		"res://assets/3d/houses/house_simple.glb",
		"res://assets/3d/houses/house_two_storey.glb",
		"res://assets/3d/shops/shop_simple.glb",
		"res://assets/3d/shops/shop_corner.glb"
	]
	for i in range(10):
		var side := -1.0 if i % 2 == 0 else 1.0
		var row := int(i / 2)
		var asset_index := (i + row) % house_paths.size()
		var packed: PackedScene = load(house_paths[asset_index]) as PackedScene
		if packed == null:
			continue
		var home := packed.instantiate() as Node3D
		if home == null:
			continue
		home.name = "East Sopore Residence %02d" % i
		home.position = Vector3(72.0 + side * 22.0, 0.0, -72.0 + float(row) * 36.0)
		home.scale = Vector3(3.8, 3.8, 3.8)
		home.rotation.y = PI if side > 0.0 else 0.0
		add_child(home)
		_dress_kashmiri_facade(home, i + 2, asset_index)
		var body := StaticBody3D.new()
		body.name = "Residential building collision"
		body.position = home.position + Vector3(0, 3.2, 0)
		var shape := CollisionShape3D.new()
		var footprint := BoxShape3D.new()
		footprint.size = Vector3(9.0, 6.4, 9.0)
		shape.shape = footprint
		body.add_child(shape)
		add_child(body)
	_make_sign(Vector3(72, 3.5, -91), "EAST SOPORE")

func _dress_kashmiri_facade(building: Node3D, index: int, asset_index: int) -> void:
	# Layered timber trim, projecting shop awnings, balconies and warm windows
	# give the repeated modular shells a more recognisable valley-town character.
	var palette := [Color(0.48, 0.30, 0.20), Color(0.62, 0.49, 0.34), Color(0.38, 0.43, 0.39), Color(0.68, 0.58, 0.43)]
	var wall_tone: Color = palette[index % palette.size()]
	var trim := _material(wall_tone.darkened(0.38))
	var wood := _material(Color(0.25, 0.16, 0.10))
	var glass := _material(Color(0.12, 0.25, 0.31))
	var warm_glass := _material(Color(0.72, 0.57, 0.34))
	var awning_colors := [Color(0.58, 0.19, 0.14), Color(0.19, 0.36, 0.29), Color(0.68, 0.53, 0.29)]
	var awning := _material(awning_colors[index % awning_colors.size()])
	# Front-facing timber bands and upper-storey window bays.
	_add_facade_box(building, "Timber belt", Vector3(0, 1.65, 2.28), Vector3(9.4, 0.16, 0.20), wood)
	_add_facade_box(building, "Roof cornice", Vector3(0, 3.48, 2.22), Vector3(10.0, 0.22, 0.42), trim)
	for side in [-1.0, 1.0]:
		_add_facade_box(building, "Upper window", Vector3(side * 2.15, 2.55, 2.30), Vector3(1.45, 1.05, 0.10), glass)
		_add_facade_box(building, "Window lintel", Vector3(side * 2.15, 3.12, 2.36), Vector3(1.72, 0.12, 0.16), wood)
		_add_facade_box(building, "Window sill", Vector3(side * 2.15, 1.98, 2.36), Vector3(1.72, 0.14, 0.18), wood)
		_add_facade_box(building, "Window mullion", Vector3(side * 2.15, 2.55, 2.39), Vector3(0.09, 1.05, 0.08), trim)
	# Shopfront awning, signboard and shutters make the market block read as a lived-in bazaar.
	if asset_index < 2:
		_add_facade_box(building, "Shop awning", Vector3(0, 1.95, 3.05), Vector3(8.4, 0.16, 1.55), awning)
		_add_facade_box(building, "Shop signboard", Vector3(0, 2.92, 2.43), Vector3(4.8, 0.52, 0.16), wood)
		_add_facade_box(building, "Left shutter", Vector3(-2.7, 0.85, 2.36), Vector3(1.5, 1.65, 0.12), trim)
		_add_facade_box(building, "Right shutter", Vector3(2.7, 0.85, 2.36), Vector3(1.5, 1.65, 0.12), trim)
	# Traditional projecting balcony with repeated timber balusters.
	if index % 3 != 1:
		_add_facade_box(building, "Balcony slab", Vector3(0, 1.72, 2.85), Vector3(6.8, 0.18, 1.45), trim)
		_add_facade_box(building, "Balcony rail top", Vector3(0, 2.55, 3.45), Vector3(6.8, 0.12, 0.12), wood)
		for post in range(9):
			_add_facade_box(building, "Balcony baluster", Vector3(-3.15 + float(post) * 0.79, 2.15, 3.45), Vector3(0.09, 0.78, 0.09), wood)
	# Subtle warm interior panes break up the repeated dark window pattern.
	if index % 2 == 0:
		_add_facade_box(building, "Warm ground window", Vector3(0, 0.95, 2.34), Vector3(1.6, 1.1, 0.08), warm_glass)

func _add_facade_box(parent: Node3D, label: String, local_pos: Vector3, box_size: Vector3, material: Material) -> void:
	var part := MeshInstance3D.new()
	part.name = label
	var mesh := BoxMesh.new()
	mesh.size = box_size
	part.mesh = mesh
	part.position = local_pos
	part.material_override = material
	parent.add_child(part)

func _build_vehicle() -> void:
	vehicle = CharacterBody3D.new()
	vehicle.name = "Sopore Hatchback"
	vehicle.position = Vector3(5, 0.05, 10)
	var chassis := MeshInstance3D.new()
	var chassis_mesh := BoxMesh.new()
	chassis_mesh.size = Vector3(2.0, 0.75, 3.7)
	chassis.mesh = chassis_mesh
	chassis.position.y = 0.78
	chassis.material_override = _material(Color(0.72, 0.18, 0.12))
	vehicle.add_child(chassis)
	var cabin := MeshInstance3D.new()
	var cabin_mesh := BoxMesh.new()
	cabin_mesh.size = Vector3(1.65, 0.72, 1.8)
	cabin.mesh = cabin_mesh
	cabin.position = Vector3(0, 1.48, -0.15)
	cabin.material_override = _material(Color(0.22, 0.34, 0.42))
	vehicle.add_child(cabin)
	for x in [-1.0, 1.0]:
		for z in [-1.2, 1.2]:
			var wheel := MeshInstance3D.new()
			var wheel_mesh := CylinderMesh.new()
			wheel_mesh.top_radius = 0.38
			wheel_mesh.bottom_radius = 0.38
			wheel_mesh.height = 0.22
			wheel.mesh = wheel_mesh
			wheel.rotation_degrees.z = 90
			wheel.position = Vector3(x, 0.42, z)
			wheel.material_override = _material(Color(0.08, 0.08, 0.08))
			vehicle.add_child(wheel)
			vehicle_wheels.append(wheel)
	var front_bumper := MeshInstance3D.new()
	var bumper_mesh := BoxMesh.new()
	bumper_mesh.size = Vector3(2.08, 0.18, 0.18)
	front_bumper.mesh = bumper_mesh
	front_bumper.position = Vector3(0, 0.48, -1.88)
	front_bumper.material_override = _material(Color(0.12, 0.13, 0.14))
	vehicle.add_child(front_bumper)
	var rear_bumper := MeshInstance3D.new()
	rear_bumper.mesh = bumper_mesh
	rear_bumper.position = Vector3(0, 0.48, 1.88)
	rear_bumper.material_override = _material(Color(0.12, 0.13, 0.14))
	vehicle.add_child(rear_bumper)
	# Door seams, side windows, mirrors and plates help the hatchback read as a car.
	for side in [-1.0, 1.0]:
		var side_glass := MeshInstance3D.new()
		var side_glass_mesh := BoxMesh.new()
		side_glass_mesh.size = Vector3(0.08, 0.42, 1.28)
		side_glass.mesh = side_glass_mesh
		side_glass.position = Vector3(side * 0.84, 1.48, -0.12)
		side_glass.material_override = _material(Color(0.12, 0.23, 0.3))
		vehicle.add_child(side_glass)
		var mirror := MeshInstance3D.new()
		var mirror_mesh := BoxMesh.new()
		mirror_mesh.size = Vector3(0.22, 0.16, 0.3)
		mirror.mesh = mirror_mesh
		mirror.position = Vector3(side * 1.08, 1.35, -0.72)
		mirror.material_override = _material(Color(0.16, 0.17, 0.18))
		vehicle.add_child(mirror)
		var door_seam := MeshInstance3D.new()
		var seam_mesh := BoxMesh.new()
		seam_mesh.size = Vector3(0.035, 0.48, 1.05)
		door_seam.mesh = seam_mesh
		door_seam.position = Vector3(side * 1.005, 0.86, 0.12)
		door_seam.material_override = _material(Color(0.34, 0.08, 0.06))
		vehicle.add_child(door_seam)
	var grille := MeshInstance3D.new()
	var grille_mesh := BoxMesh.new()
	grille_mesh.size = Vector3(0.72, 0.2, 0.06)
	grille.mesh = grille_mesh
	grille.position = Vector3(0, 0.7, -1.91)
	grille.material_override = _material(Color(0.08, 0.09, 0.1))
	vehicle.add_child(grille)
	var number_plate := MeshInstance3D.new()
	var plate_mesh := BoxMesh.new()
	plate_mesh.size = Vector3(0.72, 0.18, 0.045)
	number_plate.mesh = plate_mesh
	number_plate.position = Vector3(0, 0.48, -1.93)
	number_plate.material_override = _material(Color(0.86, 0.84, 0.72))
	vehicle.add_child(number_plate)
	for side in [-1.0, 1.0]:
		var headlight := MeshInstance3D.new()
		var light_mesh := BoxMesh.new()
		light_mesh.size = Vector3(0.42, 0.2, 0.08)
		headlight.mesh = light_mesh
		headlight.position = Vector3(side * 0.67, 0.91, -1.88)
		headlight.material_override = _material(Color(1.0, 0.88, 0.58))
		vehicle.add_child(headlight)
		var taillight := MeshInstance3D.new()
		taillight.mesh = light_mesh
		taillight.position = Vector3(side * 0.67, 0.91, 1.88)
		taillight.material_override = _material(Color(0.78, 0.08, 0.06))
		vehicle.add_child(taillight)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.0, 1.35, 3.7)
	collision.shape = shape
	collision.position.y = 0.78
	vehicle.add_child(collision)
	# Use the imported CC0 hatchback model for the player vehicle visual.
	for child in vehicle.get_children():
		if child is MeshInstance3D:
			child.visible = false
	var car_scene: PackedScene = load("res://assets/3d/vehicles/car.glb") as PackedScene
	if car_scene != null:
		var car_visual := car_scene.instantiate() as Node3D
		if car_visual != null:
			car_visual.name = "Imported Hatchback Model"
			car_visual.scale = Vector3.ONE
			vehicle.add_child(car_visual)
			_collect_vehicle_wheels(car_visual)
	add_child(vehicle)

func _collect_vehicle_wheels(root: Node) -> void:
	# Imported vehicle packs often expose wheel pivots as named nodes. Collect
	# those pivots so the visible GLB wheels animate, not only hidden placeholders.
	var node_name := root.name.to_lower()
	if root is Node3D and (node_name.contains("wheel") or node_name.contains("tire") or node_name.contains("tyre")):
		imported_vehicle_wheels.append(root as Node3D)
	for child in root.get_children():
		_collect_vehicle_wheels(child)

func _build_mission_markers() -> void:
	for i in range(mission_positions.size()):
		var marker := Area3D.new()
		marker.name = "MissionMarker_%02d" % i
		marker.position = mission_positions[i]
		marker.monitoring = true
		var collision := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = 5.0
		collision.shape = sphere
		marker.add_child(collision)

		var ring := MeshInstance3D.new()
		var ring_mesh := CylinderMesh.new()
		ring_mesh.top_radius = 2.1
		ring_mesh.bottom_radius = 2.1
		ring_mesh.height = 0.18
		ring.mesh = ring_mesh
		ring.position.y = 0.12
		ring.material_override = _material(Color(0.95, 0.72, 0.18))
		marker.add_child(ring)

		var beacon := MeshInstance3D.new()
		var beacon_mesh := SphereMesh.new()
		beacon_mesh.radius = 0.55
		beacon_mesh.height = 1.1
		beacon.mesh = beacon_mesh
		beacon.position.y = 2.2
		beacon.material_override = _material(Color(1.0, 0.82, 0.22))
		marker.add_child(beacon)
		marker.body_entered.connect(_on_mission_area_entered.bind(i))
		add_child(marker)
		marker.visible = i == mission_index

func _build_mission_pickups() -> void:
	# Mission 2: collect the five misplaced apple crates around the mandi.
	var apple_spots := [
		Vector3(-5, 0.8, -50), Vector3(3, 0.8, -55),
		Vector3(12, 0.8, -46), Vector3(18, 0.8, -57),
		Vector3(-2, 0.8, -38)
	]
	for i in range(apple_spots.size()):
		_make_pickup("Mandi Apple %02d" % i, apple_spots[i], Color(0.86, 0.18, 0.12), "apple")
	# Mission 5: find three keepsake clues along the Jhelum promenade.
	var clue_spots := [
		Vector3(-43, 0.8, -58), Vector3(-43, 0.8, -8),
		Vector3(-43, 0.8, 48)
	]
	for i in range(clue_spots.size()):
		_make_pickup("River Clue %02d" % i, clue_spots[i], Color(0.2, 0.85, 0.95), "clue")
	# Mission 3: four town route checkpoints.
	var route_spots := [
		Vector3(-38, 0.8, -32), Vector3(28, 0.8, -24),
		Vector3(38, 0.8, 32), Vector3(-18, 0.8, 58)
	]
	for i in range(route_spots.size()):
		_make_pickup("Town Route %02d" % i, route_spots[i], Color(0.95, 0.72, 0.18), "route")
	# Mission 6: pass through three orchard gates in sequence.
	var orchard_spots := [
		Vector3(55, 0.8, 54), Vector3(82, 0.8, 82),
		Vector3(110, 0.8, 48)
	]
	for i in range(orchard_spots.size()):
		_make_pickup("Orchard Gate %02d" % i, orchard_spots[i], Color(0.35, 0.9, 0.35), "orchard")
	# Mission 7: collect three festival ribbons around the square.
	var festival_spots := [
		Vector3(-5, 0.8, 65), Vector3(12, 0.8, 78),
		Vector3(24, 0.8, 65)
	]
	for i in range(festival_spots.size()):
		_make_pickup("Festival Ribbon %02d" % i, festival_spots[i], Color(0.95, 0.35, 0.75), "festival")
	# Mission 4: collect the parcel from the mandi before taking it to the market square.
	_make_pickup("Mandi Delivery Parcel", Vector3(5, 0.8, -48), Color(0.95, 0.82, 0.28), "parcel")

func _make_pickup(label_text: String, pos: Vector3, color: Color, kind: String) -> void:
	var pickup := Area3D.new()
	pickup.name = label_text
	pickup.position = pos
	var visual := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.55
	mesh.height = 1.1
	visual.mesh = mesh
	visual.material_override = _material(color)
	pickup.add_child(visual)
	pickup_home_positions[pickup.get_instance_id()] = pos
	pickup.set_meta("visual_node", visual)
	var collision := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 1.5
	collision.shape = shape
	pickup.add_child(collision)
	pickup.body_entered.connect(_on_pickup_entered.bind(pickup, kind))
	add_child(pickup)
	if pickups_by_kind.has(kind):
		pickups_by_kind[kind].append(pickup)

func _on_pickup_entered(body: Node3D, pickup: Area3D, kind: String) -> void:
	if body != players[active_player] and body != vehicle:
		return
	if kind == "apple" and mission_index == 1:
		apples_collected += 1
		pickup.queue_free()
		hint_label.text = "Apple crates found: %d/5" % apples_collected
	elif kind == "clue" and mission_index == 4:
		clues_found += 1
		pickup.queue_free()
		hint_label.text = "River clues found: %d/3" % clues_found
	elif kind == "route" and mission_index == 2:
		route_stops_found += 1
		pickup.queue_free()
		hint_label.text = "Town route stops: %d/4" % route_stops_found
	elif kind == "orchard" and mission_index == 5:
		orchard_gates_found += 1
		pickup.queue_free()
		hint_label.text = "Orchard gates passed: %d/3" % orchard_gates_found
	elif kind == "festival" and mission_index == 6:
		festival_tokens_found += 1
		pickup.queue_free()
		hint_label.text = "Festival ribbons collected: %d/3" % festival_tokens_found
	elif kind == "parcel" and mission_index == 3 and not delivery_collected:
		delivery_collected = true
		pickup.queue_free()
		hint_label.text = "Parcel collected! Deliver it to the market square before the timer runs out."
	_play_chime(740.0)
	_save_progress(false)
	_update_hud()

func _build_camera() -> void:
	camera_pivot = Node3D.new()
	add_child(camera_pivot)
	follow_camera = Camera3D.new()
	follow_camera.position = Vector3(0, 7, 10)
	follow_camera.rotation_degrees = Vector3(-28, 0, 0)
	follow_camera.fov = 72
	follow_camera.current = true
	camera_pivot.add_child(follow_camera)
	camera_pivot.global_position = players[active_player].global_position


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenDrag:
		var screen_width := get_viewport().get_visible_rect().size.x
		if event.position.x > screen_width * 0.42:
			camera_pivot.rotation.y -= event.relative.x * 0.004
			follow_camera.rotation_degrees.x = clampf(
				follow_camera.rotation_degrees.x - event.relative.y * 0.12,
				-62.0,
				-12.0
			)
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		camera_pivot.rotation.y -= event.relative.x * 0.004
		follow_camera.rotation_degrees.x = clampf(
			follow_camera.rotation_degrees.x - event.relative.y * 0.12,
			-62.0,
			-12.0
		)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)

	var panel := PanelContainer.new()
	panel.position = Vector2(18, 18)
	panel.custom_minimum_size = Vector2(390, 104)
	root.add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	hud_label = Label.new()
	column.add_child(hud_label)
	mission_label = Label.new()
	mission_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(mission_label)
	hint_label = Label.new()
	hint_label.text = "Explore Sopore • Reach the gold marker to continue"
	column.add_child(hint_label)

	_add_hold_button(root, "▲", Vector2(112, -206), "up")
	_add_hold_button(root, "▼", Vector2(112, -92), "down")
	_add_hold_button(root, "◀", Vector2(28, -149), "left")
	_add_hold_button(root, "▶", Vector2(196, -149), "right")

	var switch_button := Button.new()
	switch_button.text = "SWITCH"
	switch_button.custom_minimum_size = Vector2(128, 62)
	switch_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	switch_button.position = Vector2(-154, -88)
	switch_button.pressed.connect(_switch_character)
	root.add_child(switch_button)

	var drive_button := Button.new()
	drive_button.text = "DRIVE"
	drive_button.custom_minimum_size = Vector2(128, 62)
	drive_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	drive_button.position = Vector2(-294, -88)
	drive_button.pressed.connect(_toggle_vehicle)
	root.add_child(drive_button)

	var sprint_button := Button.new()
	sprint_button.text = "RUN"
	sprint_button.custom_minimum_size = Vector2(92, 52)
	sprint_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	sprint_button.position = Vector2(-222, -158)
	sprint_button.button_down.connect(func(): sprint_held = true)
	sprint_button.button_up.connect(func(): sprint_held = false)
	root.add_child(sprint_button)

	interaction_button = Button.new()
	interaction_button.text = "TALK"
	interaction_button.custom_minimum_size = Vector2(104, 54)
	interaction_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	interaction_button.position = Vector2(-118, -226)
	interaction_button.disabled = true
	interaction_button.pressed.connect(_talk_to_nearest_pedestrian)
	root.add_child(interaction_button)

	var horn_button := Button.new()
	horn_button.text = "HORN"
	horn_button.custom_minimum_size = Vector2(92, 52)
	horn_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	horn_button.position = Vector2(-326, -158)
	horn_button.pressed.connect(_use_horn)
	root.add_child(horn_button)
	var help_button := Button.new()
	help_button.text = "HELP"
	help_button.custom_minimum_size = Vector2(92, 52)
	help_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	help_button.position = Vector2(-118, -158)
	help_button.pressed.connect(_show_help)
	root.add_child(help_button)
	var pause_button := Button.new()
	pause_button.text = "Ⅱ"
	pause_button.custom_minimum_size = Vector2(66, 58)
	pause_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_button.position = Vector2(-84, 18)
	pause_button.pressed.connect(_toggle_pause)
	root.add_child(pause_button)
	speed_label = Label.new()
	speed_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	speed_label.position = Vector2(-250, 132)
	speed_label.custom_minimum_size = Vector2(230, 32)
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(speed_label)
	map_label = Label.new()
	map_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	map_label.position = Vector2(-250, 86)
	map_label.custom_minimum_size = Vector2(230, 46)
	map_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(map_label)
	pause_overlay = PanelContainer.new()
	pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	pause_overlay.position = Vector2(-180, -150)
	pause_overlay.custom_minimum_size = Vector2(360, 300)
	pause_overlay.visible = false
	pause_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(pause_overlay)
	var pause_column := VBoxContainer.new()
	pause_overlay.add_child(pause_column)
	var pause_title := Label.new()
	pause_title.text = "SOPORE — PAUSED"
	pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_column.add_child(pause_title)
	var resume_button := Button.new()
	resume_button.text = "RESUME"
	resume_button.pressed.connect(_toggle_pause)
	pause_column.add_child(resume_button)
	var save_button := Button.new()
	save_button.text = "SAVE PROGRESS"
	save_button.pressed.connect(_save_progress)
	pause_column.add_child(save_button)
	var map_button := Button.new()
	map_button.text = "MAP & OBJECTIVES"
	map_button.pressed.connect(_show_map)
	pause_column.add_child(map_button)
	var audio_button := Button.new()
	audio_button.text = "TOGGLE SOUND"
	audio_button.pressed.connect(_toggle_audio)
	pause_column.add_child(audio_button)
	var restart_button := Button.new()
	restart_button.text = "RESTART CAMPAIGN"
	restart_button.pressed.connect(_confirm_restart)
	pause_column.add_child(restart_button)
	var close_button := Button.new()
	close_button.text = "CLOSE"
	close_button.pressed.connect(_toggle_pause)
	pause_column.add_child(close_button)
	reset_dialog = ConfirmationDialog.new()
	reset_dialog.title = "Restart campaign?"
	reset_dialog.dialog_text = "This resets all seven missions and saved progress on this device."
	reset_dialog.ok_button_text = "RESTART"
	reset_dialog.process_mode = Node.PROCESS_MODE_ALWAYS
	reset_dialog.confirmed.connect(_reset_campaign)
	root.add_child(reset_dialog)

func _add_hold_button(parent: Control, caption: String, offset: Vector2, direction: String) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(78, 78)
	button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	button.position = offset
	button.button_down.connect(func(): _set_touch_input(direction, true))
	button.button_up.connect(func(): _set_touch_input(direction, false))
	parent.add_child(button)

func _set_touch_input(direction: String, pressed: bool) -> void:
	touch_inputs[direction] = pressed

func _update_nearby_pedestrian() -> void:
	if pedestrians.is_empty() or players.is_empty() or driving:
		nearby_pedestrian = null
		if interaction_button:
			interaction_button.disabled = true
			interaction_button.text = "TALK"
		return
	var player_position: Vector3 = players[active_player].global_position
	var best_distance := 4.8
	var best_person: Node3D = null
	for person in pedestrians:
		var distance := Vector2(person.global_position.x - player_position.x, person.global_position.z - player_position.z).length()
		if distance < best_distance:
			best_distance = distance
			best_person = person
	nearby_pedestrian = best_person
	if interaction_button:
		interaction_button.disabled = nearby_pedestrian == null
		interaction_button.text = "TALK" if nearby_pedestrian == null else "TALK ✓"

func _talk_to_nearest_pedestrian() -> void:
	if nearby_pedestrian == null or not is_instance_valid(nearby_pedestrian):
		hint_label.text = "Move closer to someone in town to talk."
		return
	var index := pedestrians.find(nearby_pedestrian)
	if index < 0:
		return
	var conversations := [
		["Welcome back! The riverfront is lovely today.", "The market gets busy before sunset.", "Have a good walk around Sopore!"],
		["Fresh kehwa makes a cold day better.", "The apple mandi is lively this season.", "Keep the river path clean, please."],
		["The bridge is a good shortcut to the promenade.", "I saw your friends near the market.", "Good luck with your town challenge!"],
		["These streets have stories in every corner.", "The orchard road is beautiful in autumn.", "See you around!"],
		["A delivery is expected at the market square.", "Watch for cyclists near the river.", "Thanks for stopping to chat."],
		["The Jhelum is calm this morning.", "There are clues hidden along the promenade.", "Enjoy the fresh air!"],
		["The festival square is being decorated.", "Your team seems ready for the challenge.", "Hope you enjoy the celebration!"],
		["The orchards look wonderful after the rain.", "Take the outer path for a nice view.", "Safe travels, friend!"]
	]
	var line_index: int = npc_dialogue_counts[index] % conversations[index].size()
	hint_label.text = "Townsperson: %s" % conversations[index][line_index]
	npc_dialogue_counts[index] += 1
	_play_chime(580.0 + float(index) * 35.0)

func _physics_process(delta: float) -> void:
	if players.is_empty():
		return
	for i in range(traffic_cars.size()):
		var traffic := traffic_cars[i]
		traffic.position.z += traffic_speeds[i] * delta
		if traffic.position.z > 92.0:
			traffic.position.z = -92.0
		elif traffic.position.z < -92.0:
			traffic.position.z = 92.0
	if mission_index == 3 and not campaign_complete:
		mission_time_remaining = maxf(0.0, mission_time_remaining - delta)
		var seconds_left := ceili(mission_time_remaining)
		if seconds_left != last_timer_display:
			last_timer_display = seconds_left
			hint_label.text = "Delivery deadline: %d seconds — reach the gold marker!" % seconds_left
			if seconds_left % 10 == 0 and seconds_left != last_autosave_second:
				last_autosave_second = seconds_left
				_save_progress(false)
		if mission_time_remaining <= 0.0:
			mission_time_remaining = 90.0
			last_timer_display = -1
			last_autosave_second = -1
			if driving:
				vehicle.global_position = Vector3(5, 0.05, 10)
				vehicle.velocity = Vector3.ZERO
			else:
				players[active_player].global_position = Vector3(5, 0.05, 10)
				players[active_player].velocity = Vector3.ZERO
			hint_label.text = "Time ran out. Try the delivery again!"
	var player := players[active_player]
	var keyboard_dir := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
	)
	var touch_dir := Vector2(
		(1.0 if touch_inputs["right"] else 0.0) - (1.0 if touch_inputs["left"] else 0.0),
		(1.0 if touch_inputs["down"] else 0.0) - (1.0 if touch_inputs["up"] else 0.0)
	)
	var input_dir := keyboard_dir + touch_dir
	if input_dir.length() > 1.0:
		input_dir = input_dir.normalized()
	var camera_forward := -camera_pivot.global_basis.z
	camera_forward.y = 0.0
	camera_forward = camera_forward.normalized()
	var camera_right := camera_pivot.global_basis.x
	camera_right.y = 0.0
	camera_right = camera_right.normalized()
	var direction := camera_right * input_dir.x + camera_forward * -input_dir.y
	if direction.length() > 1.0:
		direction = direction.normalized()
	if driving:
		# Vehicle controls: forward accelerates, backward brakes/reverses, left/right steer.
		# Steering is relative to the car rather than moving the car sideways like a character.
		var throttle := -input_dir.y
		var steering := input_dir.x
		var max_forward_speed := 25.0
		var max_reverse_speed := 7.5
		if throttle > 0.05:
			vehicle_speed = move_toward(vehicle_speed, max_forward_speed, delta * 8.5)
		elif throttle < -0.05:
			if vehicle_speed > 1.0:
				vehicle_speed = move_toward(vehicle_speed, 0.0, delta * 17.0)
			else:
				vehicle_speed = move_toward(vehicle_speed, -max_reverse_speed, delta * 5.0)
		else:
			vehicle_speed = move_toward(vehicle_speed, 0.0, delta * (1.8 if absf(vehicle_speed) > 0.1 else 0.0))
		var speed_ratio := clampf(absf(vehicle_speed) / max_forward_speed, 0.0, 1.0)
		if absf(vehicle_speed) > 0.35:
			var on_trail := absf(vehicle.global_position.x + 45.0) < 7.0 or absf(vehicle.global_position.x - 5.0) < 8.0 or absf(vehicle.global_position.x - 111.0) < 7.0 or absf(vehicle.global_position.z - 18.0) < 6.0 or absf(vehicle.global_position.z - 68.0) < 6.0
			var snow_grip := 0.66 if on_trail else 0.43
			var steering_rate := 1.65 * snow_grip * (0.28 + speed_ratio * 0.72)
			vehicle.rotation.y -= steering * steering_rate * delta * signf(vehicle_speed)
		var car_forward := -vehicle.global_basis.z
		vehicle.velocity.x = car_forward.x * vehicle_speed
		vehicle.velocity.z = car_forward.z * vehicle_speed
		if not vehicle.is_on_floor():
			vehicle.velocity.y -= GRAVITY * delta
		else:
			vehicle.velocity.y = 0.0
		vehicle.move_and_slide()
		# Damp speed after impacts so collisions feel weighty without trapping the car.
		if vehicle.get_slide_collision_count() > 0:
			vehicle_speed *= 0.72
		vehicle.global_position.x = clampf(vehicle.global_position.x, -160.0, 180.0)
		vehicle.global_position.z = clampf(vehicle.global_position.z, -135.0, 135.0)
		camera_pivot.global_position = camera_pivot.global_position.lerp(vehicle.global_position, delta * 6.0)
		camera_pivot.rotation.y = lerp_angle(camera_pivot.rotation.y, vehicle.rotation.y, delta * 2.8)
	else:
		var walk_speed := PLAYER_SPEED * (1.55 if sprint_held else 1.0)
		player.velocity.x = direction.x * walk_speed
		player.velocity.z = direction.z * walk_speed
		if direction.length() > 0.05:
			player.rotation.y = lerp_angle(player.rotation.y, atan2(direction.x, direction.z), delta * PLAYER_TURN_SPEED)
		if not player.is_on_floor():
			player.velocity.y -= GRAVITY * delta
		else:
			player.velocity.y = 0
		player.move_and_slide()
		player.global_position.x = clampf(player.global_position.x, -160.0, 180.0)
		player.global_position.z = clampf(player.global_position.z, -135.0, 135.0)
		camera_pivot.global_position = camera_pivot.global_position.lerp(player.global_position, delta * 5.0)

func _toggle_vehicle() -> void:
	var player := players[active_player]
	if not driving:
		if player.global_position.distance_to(vehicle.global_position) > 7.0:
			hint_label.text = "Walk closer to the red car to drive it."
			return
		driving = true
		player.visible = false
		vehicle.visible = true
		vehicle.global_position = player.global_position + Vector3(0, 0, -1.5)
		vehicle_speed = 0.0
		hint_label.text = "Driving: use the directional controls. Tap DRIVE again to exit."
	else:
		driving = false
		player.global_position = vehicle.global_position + Vector3(2.2, 0, 0)
		player.velocity = Vector3.ZERO
		player.visible = true
		vehicle_speed = 0.0
		hint_label.text = "Back on foot. Reach the gold mission marker."

func _switch_character() -> void:
	if driving:
		_toggle_vehicle()
	var old_position := players[active_player].global_position
	players[active_player].visible = false
	active_player = (active_player + 1) % players.size()
	players[active_player].global_position = old_position
	players[active_player].velocity = Vector3.ZERO
	players[active_player].visible = true
	_update_hud()

func _on_mission_area_entered(body: Node3D, marker_index: int) -> void:
	if campaign_complete or marker_index != mission_index or mission_complete:
		return
	if body != players[active_player] and body != vehicle:
		return
	if mission_index == 1 and apples_collected < 5:
		hint_label.text = "Find all five glowing apple crates around the mandi first (%d/5)." % apples_collected
		return
	if mission_index == 2 and route_stops_found < 4:
		hint_label.text = "Visit all four town checkpoints first (%d/4)." % route_stops_found
		return
	if mission_index == 3 and not delivery_collected:
		hint_label.text = "Pick up the parcel from the apple mandi first!"
		return
	if mission_index == 4 and clues_found < 3:
		hint_label.text = "Search the riverfront for all three clues first (%d/3)." % clues_found
		return
	if mission_index == 5 and orchard_gates_found < 3:
		hint_label.text = "Pass through all three orchard gates first (%d/3)." % orchard_gates_found
		return
	if mission_index == 6 and festival_tokens_found < 3:
		hint_label.text = "Collect all three festival ribbons first (%d/3)." % festival_tokens_found
		return
	mission_complete = true
	campaign_points += 100
	_play_chime(990.0)
	var completed_marker := get_node_or_null("MissionMarker_%02d" % mission_index)
	if completed_marker:
		completed_marker.visible = false
	mission_index += 1
	if mission_index >= mission_names.size():
		campaign_complete = true
		hint_label.text = "You completed the Sopore story! Free roam is yours."
	else:
		if mission_index == 3:
			mission_time_remaining = 90.0
			last_timer_display = -1
			last_autosave_second = -1
		var next_marker := get_node_or_null("MissionMarker_%02d" % mission_index)
		if next_marker:
			next_marker.visible = true
		hint_label.text = "Mission complete! Next objective unlocked."
	mission_complete = false
	_save_progress()
	_update_hud()


func _build_audio() -> void:
	audio_player = AudioStreamPlayer.new()
	audio_player.volume_db = -9.0
	add_child(audio_player)
	ambience_player = AudioStreamPlayer.new()
	ambience_player.volume_db = -25.0
	ambience_player.stream = _make_original_ambient_loop()
	add_child(ambience_player)
	ambience_player.play()

func _make_original_ambient_loop() -> AudioStreamWAV:
	# A quiet, original four-note ambient bed; no external music assets required.
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.stereo = false
	var sample_count := 22050 * 8
	var samples := PackedByteArray()
	samples.resize(sample_count * 2)
	var notes := [146.83, 174.61, 220.0, 196.0]
	for i in range(sample_count):
		var time := float(i) / 22050.0
		var note_index := int(time / 2.0) % notes.size()
		var local_time := fmod(time, 2.0)
		var fade := minf(1.0, local_time * 2.0) * minf(1.0, (2.0 - local_time) * 2.0)
		var tone := sin(TAU * notes[note_index] * time) * 0.55 + sin(TAU * notes[note_index] * 0.5 * time) * 0.2
		var undertone := sin(TAU * 73.42 * time) * 0.12
		samples.encode_s16(i * 2, int((tone + undertone) * fade * 900.0))
	wav.data = samples
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = sample_count
	return wav

func _use_horn() -> void:
	if driving:
		_play_chime(330.0)
		hint_label.text = "Beep!"
	else:
		hint_label.text = "Get into the car to use its horn."

func _play_chime(frequency: float = 660.0) -> void:
	if audio_player == null or audio_muted:
		return
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.stereo = false
	var samples := PackedByteArray()
	var count := 3307
	samples.resize(count * 2)
	for i in range(count):
		var t := float(i) / 22050.0
		var envelope := 1.0 - float(i) / float(count)
		samples.encode_s16(i * 2, int(sin(TAU * frequency * t) * envelope * 5000.0))
	wav.data = samples
	audio_player.stream = wav
	audio_player.play()

func _zone_name(pos: Vector3) -> String:
	if pos.x < -48.0:
		return "JHELUM RIVERFRONT"
	if pos.x > 48.0:
		return "APPLE ORCHARDS"
	if pos.z > 58.0:
		return "FESTIVAL SQUARE"
	if pos.z < -32.0:
		return "APPLE MANDI"
	return "SOPORE MARKET"

func _toggle_pause() -> void:
	game_paused = not game_paused
	pause_overlay.visible = game_paused
	get_tree().paused = game_paused

func _toggle_audio() -> void:
	audio_muted = not audio_muted
	audio_player.volume_db = -80.0 if audio_muted else -9.0
	ambience_player.volume_db = -80.0 if audio_muted else -25.0
	hint_label.text = "Sound muted." if audio_muted else "Sound enabled."

func _confirm_restart() -> void:
	reset_dialog.popup_centered()

func _reset_campaign() -> void:
	get_tree().paused = false
	game_paused = false
	pause_overlay.visible = false
	mission_index = 0
	mission_complete = false
	campaign_complete = false
	mission_time_remaining = 0.0
	last_timer_display = -1
	last_autosave_second = -1
	apples_collected = 0
	clues_found = 0
	route_stops_found = 0
	orchard_gates_found = 0
	festival_tokens_found = 0
	campaign_points = 0
	driving = false
	vehicle_speed = 0.0
	vehicle.global_position = Vector3(5, 0.05, 10)
	vehicle.rotation = Vector3.ZERO
	vehicle.velocity = Vector3.ZERO
	for i in range(players.size()):
		players[i].global_position = Vector3(-3.0 + float(i) * 2.0, 0.05, 8.0)
		players[i].rotation = Vector3.ZERO
		players[i].velocity = Vector3.ZERO
		players[i].visible = i == 0
	active_player = 0
	for kind in pickups_by_kind:
		for pickup in pickups_by_kind[kind]:
			if is_instance_valid(pickup):
				pickup.queue_free()
			pickups_by_kind[kind].clear()
	_build_mission_pickups()
	for i in range(mission_positions.size()):
		var marker := get_node_or_null("MissionMarker_%02d" % i)
		if marker:
			marker.visible = i == 0
	camera_pivot.global_position = players[0].global_position
	var config := ConfigFile.new()
	config.save(save_path)
	hint_label.text = "Fresh campaign started. Meet your friends at the riverfront."
	_update_hud()

func _show_map() -> void:
	if campaign_complete:
		hint_label.text = "Explore Jhelum riverfront, Sopore market, apple mandi and orchard outskirts."
	else:
		hint_label.text = "Map: %s. Objective: %s" % [_zone_name(mission_positions[mission_index]), mission_objectives[mission_index]]

func _save_progress(show_feedback: bool = true) -> void:
	var config := ConfigFile.new()
	config.set_value("campaign", "mission_index", mission_index)
	config.set_value("campaign", "campaign_complete", campaign_complete)
	config.set_value("campaign", "points", campaign_points)
	config.set_value("campaign", "mission_time_remaining", mission_time_remaining)
	config.set_value("progress", "apples", apples_collected)
	config.set_value("progress", "clues", clues_found)
	config.set_value("progress", "routes", route_stops_found)
	config.set_value("progress", "orchard", orchard_gates_found)
	config.set_value("progress", "festival", festival_tokens_found)
	config.set_value("progress", "delivery_collected", delivery_collected)
	config.set_value("settings", "audio_muted", audio_muted)
	config.set_value("player", "active_character", active_player)
	config.set_value("player", "position", players[active_player].global_position)
	config.set_value("player", "rotation", players[active_player].global_rotation)
	config.set_value("vehicle", "position", vehicle.global_position)
	config.set_value("vehicle", "rotation", vehicle.global_rotation)
	var error := config.save(save_path)
	if error == OK:
		if show_feedback and hint_label:
			hint_label.text = "Progress saved on this device."
		if show_feedback and not audio_muted:
			_play_chime(880.0)
	else:
		if show_feedback and hint_label:
			hint_label.text = "Save failed (%d)." % error

func _load_progress() -> void:
	var config := ConfigFile.new()
	if config.load(save_path) != OK:
		return
	mission_index = clampi(int(config.get_value("campaign", "mission_index", 0)), 0, mission_names.size() - 1)
	campaign_complete = bool(config.get_value("campaign", "campaign_complete", false))
	campaign_points = maxi(0, int(config.get_value("campaign", "points", 0)))
	mission_time_remaining = maxf(0.0, float(config.get_value("campaign", "mission_time_remaining", 90.0 if mission_index == 3 else 0.0)))
	apples_collected = clampi(int(config.get_value("progress", "apples", 0)), 0, 5)
	clues_found = clampi(int(config.get_value("progress", "clues", 0)), 0, 3)
	route_stops_found = clampi(int(config.get_value("progress", "routes", 0)), 0, 4)
	orchard_gates_found = clampi(int(config.get_value("progress", "orchard", 0)), 0, 3)
	festival_tokens_found = clampi(int(config.get_value("progress", "festival", 0)), 0, 3)
	delivery_collected = bool(config.get_value("progress", "delivery_collected", false))
	audio_muted = bool(config.get_value("settings", "audio_muted", false))
	if audio_player:
		audio_player.volume_db = -80.0 if audio_muted else -9.0
	if ambience_player:
		ambience_player.volume_db = -80.0 if audio_muted else -25.0
	active_player = clampi(int(config.get_value("player", "active_character", 0)), 0, players.size() - 1)
	var saved_position: Variant = config.get_value("player", "position", players[active_player].global_position)
	if saved_position is Vector3:
		players[active_player].global_position = saved_position
	var saved_player_rotation: Variant = config.get_value("player", "rotation", players[active_player].global_rotation)
	if saved_player_rotation is Vector3:
		players[active_player].global_rotation = saved_player_rotation
	for i in range(players.size()):
		players[i].visible = i == active_player
	var saved_car: Variant = config.get_value("vehicle", "position", vehicle.global_position)
	if saved_car is Vector3:
		vehicle.global_position = saved_car
	var saved_car_rotation: Variant = config.get_value("vehicle", "rotation", vehicle.global_rotation)
	if saved_car_rotation is Vector3:
		vehicle.global_rotation = saved_car_rotation
	for i in range(mission_positions.size()):
		var marker := get_node_or_null("MissionMarker_%02d" % i)
		if marker:
			marker.visible = not campaign_complete and i == mission_index
	if mission_index == 3 and mission_time_remaining <= 0.0:
		mission_time_remaining = 90.0
	var collected_by_kind := {"apple": apples_collected, "clue": clues_found, "route": route_stops_found, "orchard": orchard_gates_found, "festival": festival_tokens_found, "parcel": 1 if delivery_collected else 0}
	for kind in collected_by_kind:
		var collected: int = collected_by_kind[kind]
		var entries: Array = pickups_by_kind[kind]
		for i in range(mini(collected, entries.size())):
			if is_instance_valid(entries[i]):
				entries[i].queue_free()

func _exit_tree() -> void:
	if not players.is_empty() and vehicle != null:
		_save_progress(false)

func _show_help() -> void:
	hint_label.text = "Use the left controls to walk. SWITCH changes friend. Reach the gold marker."

func _update_hud() -> void:
	if hud_label:
		hud_label.text = "GTA KASHMIR  |  " + players[active_player].name + "  |  POINTS " + str(campaign_points)
	if mission_label:
		if campaign_complete:
			mission_label.text = "CAMPAIGN COMPLETE\nExplore Sopore in free roam."
		else:
			mission_label.text = "MISSION %d/7: %s\n%s\n%s" % [mission_index + 1, mission_names[mission_index], mission_objectives[mission_index], _mission_progress_text()]

func _mission_progress_text() -> String:
	match mission_index:
		1:
			return "Apple crates: %d/5" % apples_collected
		2:
			return "Town checkpoints: %d/4" % route_stops_found
		3:
			return ("Collect the mandi parcel • %d sec" % ceili(mission_time_remaining)) if not delivery_collected else ("Deliver the parcel • %d sec" % ceili(mission_time_remaining))
		4:
			return "River clues: %d/3" % clues_found
		5:
			return "Orchard gates: %d/3" % orchard_gates_found
		6:
			return "Festival ribbons: %d/3" % festival_tokens_found
	return "Reach the gold marker to continue"

func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	return material
