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
	var required_assets := [
		"res://assets/3d/vehicles/car.glb",
		"res://assets/3d/vehicles/taxi.glb",
		"res://assets/3d/structures/bridge.glb",
		"res://assets/3d/vegetation/woodland_trees.glb",
		"res://assets/3d/shops/market_stalls.glb"
	]
	for asset_path in required_assets:
		if not ResourceLoader.exists(asset_path):
			push_error("SMOKE TEST FAILED: missing asset " + asset_path)
			quit(1)
			return
	print("SMOKE TEST PASSED: four characters, seven missions, vehicle, markers and imported assets loaded.")
	# Exit directly after assertions. Freeing this large generated scene during
	# headless dummy-renderer teardown produces engine-only mesh warnings.
	quit(0)
