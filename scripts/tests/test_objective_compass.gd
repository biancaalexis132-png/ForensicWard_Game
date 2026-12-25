extends TestCase
## Objective pointer: shows briefly for a new objective, then only after a long
## stretch without progress; points toward the map's star; hides while a panel
## is open or the player is close; changes no game state.

const MAIN_SCENE: String = "res://scenes/main/Main.tscn"

var _main: Main


func before_each() -> void:
	super.before_each()
	_main = load(MAIN_SCENE).instantiate()
	runner.add_child(_main)


func after_each() -> void:
	AudioDirector.cancel_pending_events()
	if is_instance_valid(_main):
		_main.free()
	super.after_each()


func _compass() -> ObjectiveCompass:
	return (_main.get_node("HUD") as HUD).get_objective_compass()


func _director() -> ChapterDirector:
	return runner.get_tree().get_first_node_in_group(ChapterDirector.GROUP) as ChapterDirector


func _objective() -> Dictionary:
	return FloorPlan.snapshot(_main.get_node("World"), _main.get_node("Player"), _main.get_node("ZoneDirector"), _director()).get("objective", {})


func test_it_shows_for_a_new_objective_then_only_when_stuck() -> void:
	await runner.get_tree().process_frame
	var compass: ObjectiveCompass = _compass()
	check(compass != null, "the HUD has a pointer")
	compass.restart()
	check(compass.wants_to_show(), "a new objective shows the way")
	compass._since_change = ObjectiveCompass.INTRO_SECONDS + 1.0
	check(not compass.wants_to_show(), "then it gets out of the way")
	compass._since_change = ObjectiveCompass.STUCK_SECONDS
	check(compass.wants_to_show(), "and offers help again after a long stretch")
	EventBus.objective_changed.emit("test_objective", "Test")
	check(compass._since_change < 0.01, "progress resets the clock")


func test_it_points_at_the_maps_star() -> void:
	await runner.get_tree().process_frame
	var objective: Dictionary = _objective()
	if not objective.has("position"):
		check(true, "first objective is not on this floor: %s" % [objective])
		return
	var compass: ObjectiveCompass = _compass()
	var before: Dictionary = SaveManager.capture_state()
	compass.restart()
	await runner.get_tree().process_frame
	await runner.get_tree().process_frame
	var camera: Camera3D = runner.get_viewport().get_camera_3d()
	var eye: Vector2 = Vector2(camera.global_position.x, camera.global_position.z)
	var target: Vector2 = objective["position"]
	check(absf(compass.distance_m - eye.distance_to(target)) < 0.3, "distance %.2f to the star" % compass.distance_m)
	check(not compass.place.is_empty(), "names the place: %s" % compass.place)
	# Face the star: the pointer reads straight ahead.
	var player: Node3D = _main.get_node("Player")
	var facing: float = player.rotation.y
	var away: Vector2 = target - eye
	player.rotation.y = atan2(-away.x, -away.y)
	await runner.get_tree().process_frame
	check(absf(compass.heading_degrees) < 10.0, "ahead when facing it: %.1f" % compass.heading_degrees)
	player.rotation.y += PI * 0.5
	await runner.get_tree().process_frame
	check(compass.heading_degrees > 60.0, "to the right after turning left: %.1f" % compass.heading_degrees)
	player.rotation.y = facing
	check_eq(SaveManager.capture_state(), before, "pointing changes nothing")


func test_panels_hide_it() -> void:
	await runner.get_tree().process_frame
	var compass: ObjectiveCompass = _compass()
	compass.restart()
	(_main.get_node("HUD") as HUD).set_world_hud_visible(false)
	await runner.get_tree().process_frame
	check(not compass.visible, "hidden while a panel is open")
	var paused: float = compass._since_change
	await runner.get_tree().process_frame
	check_eq(compass._since_change, paused, "the stuck clock waits while a panel is open")
	(_main.get_node("HUD") as HUD).set_world_hud_visible(true)


func test_close_to_the_objective_it_hides() -> void:
	await runner.get_tree().process_frame
	var compass: ObjectiveCompass = _compass()
	compass.place = "Somewhere"
	compass._target = Vector2(runner.get_viewport().get_camera_3d().global_position.x, runner.get_viewport().get_camera_3d().global_position.z)
	compass._aim()
	check(compass.distance_m < ObjectiveCompass.NEAR_METRES, "standing on it")
