extends TestCase
## Ward lighting: at night the clinical wing dims (corridor low, nursing
## station bright, ceiling panels follow), the day setting comes back with the
## day shift, unlisted scenes are never touched, and no game state changes.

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


func _lighting() -> WardLighting:
	return _main.get_node("World").get_node_or_null("WardLighting") as WardLighting


func _energy_in(scene: String) -> float:
	var total: float = 0.0
	for light: Light3D in (_main.get_node("World") as AuthoredWorld).get_lights():
		if WardLighting.scene_of(light) == scene and not light is FlickerLight:
			total += light.light_energy
	return total


func _panel_in(scene: String) -> Color:
	for mesh: MeshInstance3D in _main.get_node("World").find_children(scene + "_Ceiling", "MeshInstance3D", true, false):
		for surface: int in mesh.mesh.get_surface_count():
			var material: BaseMaterial3D = mesh.get_active_material(surface) as BaseMaterial3D
			if material != null and material.resource_name == WardLighting.PANEL_MATERIAL:
				return material.albedo_color
	return Color.BLACK


func test_data_names_only_clinical_scenes() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(WardLighting.DATA_PATH))
	check(data is Dictionary and data.has("day") and data.has("night"), "day and night profiles")
	for shift: String in ["day", "night"]:
		for scene: String in data[shift].get("scenes", {}):
			check(scene.begins_with("ENV_") and not "Historic" in scene and not "WardZero" in scene and not "W0" in scene,
					"%s profile touches only the clinical wing: %s" % [shift, scene])


func test_night_dims_the_ward_and_day_restores_it() -> void:
	await runner.get_tree().process_frame
	await runner.get_tree().process_frame
	check(_lighting() != null, "the world has its lighting director")
	var before: Dictionary = SaveManager.capture_state()
	var corridor_day: float = _energy_in("ENV_ClinicalCorridor_20m")
	var station_day: float = _energy_in("ENV_NursingStation")
	var panel_day: Color = _panel_in("ENV_ClinicalCorridor_20m")
	check(corridor_day > 0.0 and station_day > 0.0, "the ward is lit by day")
	TimeManager.advance_to_next_shift()
	await runner.get_tree().process_frame
	check_eq(_lighting().profile_name(), "night", "night shift")
	var corridor_night: float = _energy_in("ENV_ClinicalCorridor_20m")
	var station_night: float = _energy_in("ENV_NursingStation")
	check(corridor_night < corridor_day * 0.5, "the corridor dims: %.2f -> %.2f" % [corridor_day, corridor_night])
	check(station_night > corridor_night, "the nursing station stays the brightest place")
	check(_panel_in("ENV_ClinicalCorridor_20m").get_luminance() < panel_day.get_luminance(), "the ceiling panels dim with it")
	TimeManager.advance_to_next_shift()
	await runner.get_tree().process_frame
	check(is_equal_approx(_energy_in("ENV_ClinicalCorridor_20m"), corridor_day), "the day setting comes back")
	# Time moved, but lighting itself writes nothing.
	var after: Dictionary = SaveManager.capture_state()
	after.erase("time")
	before.erase("time")
	check_eq(after.keys(), before.keys(), "no new save state")


func test_scene_of_skips_a_scenes_own_meshes() -> void:
	var root: Node3D = Node3D.new()
	root.name = "ENV_Test"
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.name = "ENV_Test_Ceiling"
	root.add_child(mesh)
	check_eq(WardLighting.scene_of(mesh), "ENV_Test", "the scene, not its ceiling mesh")
	root.free()
