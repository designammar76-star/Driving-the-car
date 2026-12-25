extends Node

const CASES := [
	{"scene": "res://scenes/world/previews/grand_lagoon_preview_a.tscn", "variant": "A", "asset": "VariantA_ApexFrontage"},
	{"scene": "res://scenes/world/previews/grand_lagoon_preview_b.tscn", "variant": "B", "asset": "VariantB_SecondaryPark"}
]


func _ready() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	var failures: Array[String] = []
	for data in CASES:
		var variant := str(data["variant"])
		var packed := load(str(data["scene"])) as PackedScene
		if packed == null:
			failures.append("%s: preview scene failed to load" % variant)
			continue

		var preview := packed.instantiate() as Node3D
		if preview == null:
			failures.append("%s: preview root is invalid" % variant)
			continue
		add_child(preview)
		var authored_metro: Node3D = null

		var initialized := false
		for _frame in range(300):
			await get_tree().process_frame
			if bool(preview.get("_built")):
				initialized = true
				break

		if not initialized:
			failures.append("%s: streamed chunks/blockout did not initialize within 300 frames" % variant)
		else:
			var controller := preview
			var center := preview.get_node_or_null("MetropolisWorld/WorldStreamer/MetroCenter") as Node3D
			var north := preview.get_node_or_null("MetropolisWorld/WorldStreamer/MetroNorth") as Node3D
			var bridge := center.get_node_or_null("FuturisticBridge_Main") as Node3D if center != null else null
			var water := controller.get_node_or_null("GrandLagoon_WaterPreview") as MeshInstance3D
			var island := controller.get_node_or_null("GrandLagoon_FountainIsland") as StaticBody3D
			var fountain := controller.get_node_or_null("GrandLagoon_ApprovedFountain") as Node3D
			var fountain_model: Node3D = fountain.get_node_or_null("ApprovedFountainGLB") as Node3D if fountain != null else null

			authored_metro = (load("res://scenes/world/chunks/metro_center.tscn") as PackedScene).instantiate() as Node3D
			var authored_bridge := authored_metro.get_node_or_null("FuturisticBridge_Main") as Node3D if authored_metro != null else null
			print("DEBUG authored V5 transform: ", authored_bridge.transform if authored_bridge != null else "missing")
			if bridge != null:
				print("DEBUG V5 children: ", bridge.get_children())
			var bridge_ok := bridge != null and bridge.scale.is_equal_approx(Vector3(0.85, 0.85, 0.85)) and authored_bridge != null and authored_bridge.position.is_equal_approx(Vector3(0.0, 0.0, -92.0)) and authored_bridge.rotation_degrees.is_equal_approx(Vector3.ZERO) and authored_bridge.scale.is_equal_approx(Vector3(0.85, 0.85, 0.85))
			var center_ground := center.get_node_or_null("GrandLagoonPreview_Ground/LandCollision") as CollisionShape3D if center != null else null
			var north_ground := north.get_node_or_null("GrandLagoonPreview_Ground/LandCollision") as CollisionShape3D if north != null else null
			var ground_ok := center != null and north != null and center.get_node_or_null("GroundBody") == null and north.get_node_or_null("GroundBody") == null and center_ground != null and center_ground.shape != null and north_ground != null and north_ground.shape != null
			var roads_ok := _has_body(controller, "GrandLagoon_EastBankBoulevard") and _has_body(controller, "GrandLagoon_WestBankAccess") and _has_body(controller, "GrandLagoon_EastBridgeTieIn") and _has_body(controller, "GrandLagoon_WestBridgeTieIn") and _has_body(controller, "GrandLagoon_SouthRoadConnection")
			var fountain_ok := fountain_model != null and bool(fountain_model.get_meta("headless_asset_proxy", false)) and str(fountain_model.get_meta("asset_path", "")) == "res://assets/world/modern_fountain.glb"
			var variant_node := controller.get_node_or_null(NodePath(str(data["asset"])))
			var variant_ok := str(controller.get("variant_id")) == variant and variant_node != null
			var moved_ok := controller.get_node_or_null("central_apex_tower_north__GrandLagoonRelocated") != null
			var width_ok := absf(float(controller.call("_lake_half_width", -92.0)) * 2.0 - 210.35) < 0.5 and water != null and water.mesh != null

			print("GRAND LAGOON DEBUG ", variant)
			print("DEBUG chunks: center=", center, " north=", north)
			if center != null:
				for child in center.get_children():
					print("DEBUG center child: ", child.name, " class=", child.get_class())
			if north != null:
				for child in north.get_children():
					print("DEBUG north child: ", child.name, " class=", child.get_class())
			if bridge != null:
				print("DEBUG V5 local transform: ", bridge.position, " / ", bridge.rotation_degrees, " / ", bridge.scale)
			for road_name in ["GrandLagoon_EastBankBoulevard", "GrandLagoon_WestBankAccess", "GrandLagoon_EastBridgeTieIn", "GrandLagoon_WestBridgeTieIn", "GrandLagoon_SouthRoadConnection"]:
				var road_debug := controller.get_node_or_null(NodePath(road_name)) as StaticBody3D
				var road_collision := road_debug.get_node_or_null("CollisionShape3D") as CollisionShape3D if road_debug != null else null
				print("DEBUG road ", road_name, ": ", road_debug, " shape=", road_collision.shape if road_collision != null else null)

			if not bridge_ok:
				failures.append("%s: protected V5 transform mismatch" % variant)
			if not ground_ok:
				failures.append("%s: basin ground/collision was not rebuilt" % variant)
			if not roads_ok:
				failures.append("%s: bank road/tie-in collision is missing" % variant)
			if not fountain_ok:
				failures.append("%s: fountain GLB proxy is missing or points to the wrong asset" % variant)
			if not variant_ok:
				failures.append("%s: A/B-specific frontage asset is missing" % variant)
			if not moved_ok:
				failures.append("%s: relocated north tower is not preserved outside the chunk" % variant)
			if not width_ok:
				failures.append("%s: lake water footprint/crossing width is invalid" % variant)

		if is_instance_valid(authored_metro):
			authored_metro.free()
		preview.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame

	if failures.is_empty():
		print("GRAND LAGOON RUNTIME CHECK — A AND B PASSED")
		get_tree().quit(0)
	else:
		for failure in failures:
			push_error("GRAND LAGOON RUNTIME CHECK — " + failure)
		get_tree().quit(1)


func _has_body(parent: Node, body_name: String) -> bool:
	var body := parent.get_node_or_null(body_name) as StaticBody3D
	if body == null:
		return false
	var collision := body.get_node_or_null("CollisionShape3D") as CollisionShape3D
	return collision != null and collision.shape != null
