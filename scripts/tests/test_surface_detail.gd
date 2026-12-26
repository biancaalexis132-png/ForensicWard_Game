extends TestCase
## Surface detail: terminals, the defibrillator, certificate frames and notice
## boards in the built ward carry their art, laid over the front face, and the
## pass changes no game state.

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


func _overlays(art: String) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for node: Node in _main.get_node("World").find_children(SurfaceDetail.NODE_PREFIX + "*", "MeshInstance3D", true, false):
		var material: StandardMaterial3D = (node as MeshInstance3D).material_override as StandardMaterial3D
		if material != null and material.resource_name == "M_SurfaceDetail_" + art:
			found.append(node)
	return found


func test_every_art_file_loads() -> void:
	for rule: Dictionary in SurfaceDetail.RULES:
		check(load(SurfaceDetail.TEXTURE_DIR + str(rule["art"]) + ".png") is Texture2D, "%s loads" % rule["art"])


func test_the_ward_shows_screens_certificates_and_notices() -> void:
	await runner.get_tree().process_frame
	# Office and nursing station terminals, front and back.
	check(_overlays("ehr_lock_screen").size() >= 4, "terminals show a lock screen: %d" % _overlays("ehr_lock_screen").size())
	check(_overlays("defib_standby").size() >= 2, "the crash trolley's defibrillator shows standby")
	check(_overlays("certificate_training").size() >= 2, "the office certificates have a certificate")
	check(_overlays("notice_board_ward").size() >= 1, "the nursing station notice board has notices")
	var lit: int = 0
	for quad: MeshInstance3D in _overlays("ehr_lock_screen"):
		var glow: OmniLight3D = quad.get_node_or_null("Glow") as OmniLight3D
		if glow != null:
			lit += 1
			check(not glow.shadow_enabled and glow.omni_range <= 1.5, "a faint, shadowless spill")
	check_eq(lit * 2, _overlays("ehr_lock_screen").size(), "one spill per terminal, from the front")


func test_art_sits_just_in_front_of_the_face_it_covers() -> void:
	await runner.get_tree().process_frame
	for quad: MeshInstance3D in _overlays("certificate_training"):
		var frame: MeshInstance3D = quad.get_parent() as MeshInstance3D
		check(quad.position.z > 0.0 and quad.position.z <= frame.mesh.get_aabb().end.z + 0.01, "on the front of the frame: %.4f" % quad.position.z)
		var size: Vector2 = (quad.mesh as QuadMesh).size
		check(size.x < frame.mesh.get_aabb().size.x and size.y < frame.mesh.get_aabb().size.y, "inside the frame")
		check(quad.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "casts no shadow")


func test_applying_twice_adds_nothing_and_changes_no_state() -> void:
	await runner.get_tree().process_frame
	var before: Dictionary = SaveManager.capture_state()
	var count: int = _main.get_node("World").find_children(SurfaceDetail.NODE_PREFIX + "*", "MeshInstance3D", true, false).size()
	check_eq(SurfaceDetail.apply(_main.get_node("World")), 0, "a second pass adds nothing")
	check_eq(_main.get_node("World").find_children(SurfaceDetail.NODE_PREFIX + "*", "MeshInstance3D", true, false).size(), count, "same overlays")
	check_eq(SaveManager.capture_state(), before, "game state unchanged")


func _zone_overlays(zone_id: String) -> Array[String]:
	var world: AuthoredWorld = _main.get_node("World") as AuthoredWorld
	if not world.has_zone(zone_id):
		world.build_zone(zone_id, AuthoredWorld.load_zone_scenes(zone_id))
	var props: Array[String] = []
	for node: Node in world.get_zone_root(zone_id).find_children(SurfaceDetail.NODE_PREFIX + "*", "MeshInstance3D", true, false):
		props.append(String(node.get_parent().get_parent().name))
	return props


func test_the_old_wing_and_ward_zero_keep_their_period_boards() -> void:
	await runner.get_tree().process_frame
	for zone_id: String in SurfaceDetail.PERIOD_ZONES:
		check_eq(_zone_overlays(zone_id), [] as Array[String], zone_id + " has no modern signage")


func test_a_switched_off_terminal_shows_no_lock_screen() -> void:
	await runner.get_tree().process_frame
	var props: Array[String] = _zone_overlays("zone_research_level")
	check(not "PO_Terminal_Offline" in props, "the offline terminal stays dark")
	check("OA_Terminal" in props, "working terminals still show their screen")
