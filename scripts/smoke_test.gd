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
	var expected_counts := {"apple": 5, "route": 4, "clue": 3, "orchard": 3, "festival": 3, "parcel": 1}
	for kind in expected_counts:
		if pickups[kind].size() != expected_counts[kind]:
			push_error("SMOKE TEST FAILED: incorrect %s objective count" % kind)
			quit(1)
			return

	var npc_animators: Array = game.get("pedestrian_animation_players")
	if npc_animators.size() != 8:
		push_error("SMOKE TEST FAILED: expected eight animated town pedestrians")
		quit(1)
		return
	for animator in npc_animators:
		if animator == null or animator.get_animation_list().is_empty():
			push_error("SMOKE TEST FAILED: a town pedestrian has no usable animation")
			quit(1)
			return

	# Play the full seven-mission campaign through the same handlers used in-game.
	var player: Node3D = players[0]
	game.call("_on_mission_area_entered", player, 0)
	if int(game.get("mission_index")) != 1 or int(game.get("campaign_points")) != 100:
		push_error("SMOKE TEST FAILED: opening mission did not award its completion")
		quit(1)
		return

	var campaign_steps := [
		{"kind":"apple", "count":5, "counter":"apples_collected", "marker":1, "next":2},
		{"kind":"route", "count":4, "counter":"route_stops_found", "marker":2, "next":3}
	]
	for step in campaign_steps:
		var kind: String = step["kind"]
		for pickup_index in range(step["count"]):
			game.call("_on_pickup_entered", player, pickups[kind][pickup_index], kind)
		if int(game.get(step["counter"])) != step["count"]:
			push_error("SMOKE TEST FAILED: mission objective collection incomplete for " + kind)
			quit(1)
			return
		game.call("_on_mission_area_entered", player, step["marker"])
		if int(game.get("mission_index")) != step["next"]:
			push_error("SMOKE TEST FAILED: campaign did not advance after " + kind)
			quit(1)
			return

	if float(game.get("mission_time_remaining")) != 90.0:
		push_error("SMOKE TEST FAILED: timed delivery did not start with 90 seconds")
		quit(1)
		return
	# The market-square destination must reject the player until the mandi parcel is collected.
	game.call("_on_mission_area_entered", player, 3)
	if int(game.get("mission_index")) != 3:
		push_error("SMOKE TEST FAILED: delivery completed without collecting the parcel")
		quit(1)
		return
	game.call("_on_pickup_entered", player, pickups["parcel"][0], "parcel")
	if not bool(game.get("delivery_collected")):
		push_error("SMOKE TEST FAILED: mandi parcel did not register")
		quit(1)
		return
	game.call("_on_mission_area_entered", player, 3)
	if int(game.get("mission_index")) != 4:
		push_error("SMOKE TEST FAILED: delivery did not complete after parcel collection")
		quit(1)
		return

	var later_steps := [
		{"kind":"clue", "count":3, "counter":"clues_found", "marker":4, "next":5},
		{"kind":"orchard", "count":3, "counter":"orchard_gates_found", "marker":5, "next":6},
		{"kind":"festival", "count":3, "counter":"festival_tokens_found", "marker":6, "next":7}
	]
	for step in later_steps:
		var kind: String = step["kind"]
		for pickup_index in range(step["count"]):
			game.call("_on_pickup_entered", player, pickups[kind][pickup_index], kind)
		if int(game.get(step["counter"])) != step["count"]:
			push_error("SMOKE TEST FAILED: mission objective collection incomplete for " + kind)
			quit(1)
			return
		game.call("_on_mission_area_entered", player, step["marker"])
		if int(game.get("mission_index")) != step["next"]:
			push_error("SMOKE TEST FAILED: campaign did not advance after " + kind)
			quit(1)
			return

	if not bool(game.get("campaign_complete")) or int(game.get("campaign_points")) != 700:
		push_error("SMOKE TEST FAILED: final campaign completion/reward is incorrect")
		quit(1)
		return

	print("SMOKE TEST PASSED: complete seven-mission campaign, 700-point rewards, all pickups, four animated friends, eight animated pedestrians, traffic collision bodies and imported trees.")
	quit(0)
