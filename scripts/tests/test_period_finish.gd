extends TestCase
## The closed historic wing and Ward Zero look closed: their finishes are aged,
## dust drifts under their lamps, and while the player is down there the fill
## dims and a haze comes in. The clinical wing is untouched, the basement's own
## lights keep their energy, and nothing is saved.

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


func _world() -> AuthoredWorld:
	return _main.get_node("World") as AuthoredWorld


func _root(zone_id: String) -> Node3D:
	if not _world().has_zone(zone_id):
		_world().build_zone(zone_id, AuthoredWorld.load_zone_scenes(zone_id))
	return _world().get_zone_root(zone_id)


func _aged_surfaces(root: Node) -> int:
	var count: int = 0
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for surface: int in mesh.get_surface_override_material_count():
			var material: Material = mesh.get_surface_override_material(surface)
			if material != null and material.resource_name.ends_with("_Period"):
				count += 1
	return count


func _environment() -> Environment:
	return (_world().get_node("WorldEnvironment") as WorldEnvironment).environment


func test_the_basement_is_aged_and_the_ward_is_not() -> void:
	await runner.get_tree().process_frame
	check_eq(_aged_surfaces(_root("zone_clinical_wing")), 0, "the clinical wing keeps its finishes")
	check_eq(_root("zone_clinical_wing").find_children(PeriodFinish.DUST_NAME, "", true, false).size(), 0, "no dust upstairs")
	for zone_id: String in PeriodFinish.PERIOD_ZONES:
		var root: Node3D = _root(zone_id)
		check(_aged_surfaces(root) > 10, zone_id + " finishes are aged")
		check(root.find_children(PeriodFinish.DUST_NAME, "CPUParticles3D", true, false).size() > 3, zone_id + " has dust")


func test_applying_twice_adds_nothing() -> void:
	await runner.get_tree().process_frame
	var root: Node3D = _root("zone_historic_sublevel")
	var dust: int = root.find_children(PeriodFinish.DUST_NAME, "", true, false).size()
	var cached: int = PeriodFinish._materials.size()
	PeriodFinish.apply(root, "zone_historic_sublevel")
	check_eq(root.find_children(PeriodFinish.DUST_NAME, "", true, false).size(), dust, "no extra dust")
	check_eq(PeriodFinish._materials.size(), cached, "no extra materials")


func test_the_basement_lights_keep_their_energy() -> void:
	await runner.get_tree().process_frame
	var root: Node3D = _root("zone_ward_zero")
	var before: Dictionary = {}
	for light: Light3D in root.find_children("*", "Light3D", true, false):
		before[light] = light.light_energy
	EventBus.zone_changed.emit("zone_ward_zero", "zone_historic_sublevel")
	await runner.get_tree().process_frame
	for light: Light3D in before:
		if not light is FlickerLight:
			check_eq(light.light_energy, before[light], "%s unchanged" % light.name)


func test_haze_comes_in_downstairs_and_lifts_upstairs() -> void:
	await runner.get_tree().process_frame
	var lighting: WardLighting = _world().get_node("WardLighting") as WardLighting
	lighting.apply()
	var upstairs_fog: bool = _environment().fog_enabled
	var upstairs_fill: float = _environment().ambient_light_energy
	EventBus.zone_changed.emit("zone_historic_sublevel", "zone_clinical_wing")
	await runner.get_tree().process_frame
	check(lighting.in_period_zone(), "in the basement")
	check(_environment().fog_enabled, "haze downstairs")
	check(_environment().ambient_light_energy < upstairs_fill, "dimmer fill downstairs")
	EventBus.zone_changed.emit("zone_clinical_wing", "zone_historic_sublevel")
	await runner.get_tree().process_frame
	check_eq(_environment().fog_enabled, upstairs_fog, "haze lifts upstairs")
	check_eq(_environment().ambient_light_energy, upstairs_fill, "fill restored upstairs")


func test_no_new_save_state() -> void:
	await runner.get_tree().process_frame
	var before: Dictionary = SaveManager.capture_state()
	_root("zone_ward_zero")
	EventBus.zone_changed.emit("zone_ward_zero", "zone_clinical_wing")
	await runner.get_tree().process_frame
	var after: Dictionary = SaveManager.capture_state()
	after.erase("time")
	before.erase("time")
	check_eq(after.keys(), before.keys(), "no new save state")
