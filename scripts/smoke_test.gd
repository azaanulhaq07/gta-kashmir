extends SceneTree

func _initialize() -> void:
	call_deferred("_run_smoke_test")

func _run_smoke_test() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		push_error("SMOKE TEST FAILED: main scene could not be loaded")
		quit(1)
		return
	var game := packed.instantiate()
	root.add_child(game)
	await process_frame

	var players: Array = game.get("players")
	if players.size() != 4:
		push_error("SMOKE TEST FAILED: expected four playable characters")
		quit(1)
		return
	if game.get("mission_names").size() != 7:
		push_error("SMOKE TEST FAILED: expected seven campaign missions")
		quit(1)
		return
	if game.get("vehicle") == null:
		push_error("SMOKE TEST FAILED: player vehicle was not created")
		quit(1)
		return
	for i in range(7):
		if game.get_node_or_null("MissionMarker_%02d" % i) == null:
			push_error("SMOKE TEST FAILED: missing mission marker %d" % i)
			quit(1)
			return

	var required_character_assets := [
		"res://assets/characters/player_1.glb",
		"res://assets/characters/player_2.glb",
		"res://assets/characters/player_3.glb",
		"res://assets/characters/player_4.glb",
		"res://assets/characters/town_npc_1.glb",
		"res://assets/characters/town_npc_2.glb",
		"res://assets/characters/town_npc_3.glb",
		"res://assets/characters/town_npc_4.glb"
	]
	for asset_path in required_character_assets:
		if not ResourceLoader.exists(asset_path):
			push_error("SMOKE TEST FAILED: missing rigged character asset " + asset_path)
			quit(1)
			return
	var animators: Array = game.get("player_animation_players")
	if animators.size() != 4:
		push_error("SMOKE TEST FAILED: four rigged playable models were not configured")
		quit(1)
		return
	for animator in animators:
		if animator == null:
			push_error("SMOKE TEST FAILED: a playable model has no AnimationPlayer")
			quit(1)
			return

	var traffic: Array = game.get("traffic_cars")
	if traffic.size() != 4:
		push_error("SMOKE TEST FAILED: expected four traffic vehicles")
		quit(1)
		return
	for car in traffic:
		if not (car is AnimatableBody3D) or car.get_child_count() < 2 or not (car.get_child(0) is CollisionShape3D):
			push_error("SMOKE TEST FAILED: traffic vehicle missing physics collision body")
			quit(1)
			return
	if int(game.get("imported_tree_count")) <= 0:
		push_error("SMOKE TEST FAILED: imported woodland trees were not instantiated")
		quit(1)
		return

	var pickups: Dictionary = game.get("pickups_by_kind")
	var expected_counts := {"apple": 5, "route": 4, "clue": 3, "orchard": 3, "festival": 3}
	for kind in expected_counts:
		if pickups[kind].size() != expected_counts[kind]:
			push_error("SMOKE TEST FAILED: incorrect %s objective count" % kind)
			quit(1)
			return

	# Exercise each collection path instead of checking only that the nodes exist.
	var checks := [
		["apple", "apples_collected", 1],
		["route", "route_stops_found", 2],
		["clue", "clues_found", 4],
		["orchard", "orchard_gates_found", 5],
		["festival", "festival_tokens_found", 6]
	]
	for check in checks:
		game.set("mission_index", check[2])
		var pickup: Area3D = pickups[check[0]][0]
		game.call("_on_pickup_entered", players[0], pickup, check[0])
		if int(game.get(check[1])) != 1:
			push_error("SMOKE TEST FAILED: %s collection did not update progress" % check[0])
			quit(1)
			return

	print("SMOKE TEST PASSED: four characters, seven missions, traffic collisions, imported trees and all five objective collection paths.")
	quit(0)
