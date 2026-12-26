extends TestCase
## Room details below the hospital: the historic sublevel and Ward Zero list
## props worth a closer look. Each listed prop exists in its zone, gets a
## "Look at" prompt, and nothing already usable (a story terminal, a door, an
## anomaly state prop) is taken over.

const MAIN_SCENE: String = "res://scenes/main/Main.tscn"
const ZONES: Array[String] = ["zone_historic_sublevel", "zone_ward_zero"]
## Props whose look changes with an anomaly state group stay unlisted, so a
## description never describes the wrong state.
const STATE_PROPS: Array[String] = ["W0T_Wheelchair_Echo", "Sign_W0_Cell_Displaced", "IC_Chair_Moved",
		"IR_Teleprinter", "OM_ChartRecorder", "IR_RelayCabinet", "NS_Clock_Stopped", "AO_Clock_Stopped"]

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


func _root(zone_id: String) -> Node3D:
	var world: AuthoredWorld = _main.get_node("World") as AuthoredWorld
	if not world.has_zone(zone_id):
		world.build_zone(zone_id, AuthoredWorld.load_zone_scenes(zone_id))
	return world.get_zone_root(zone_id)


func test_data_is_valid() -> void:
	check_eq(RoomDetails.validate(), [] as Array[String], "room_details.json is valid")


func test_every_basement_prop_is_lookable() -> void:
	await runner.get_tree().process_frame
	for zone_id: String in ZONES:
		var items: Array = RoomDetails.load_data()["zones"].get(zone_id, [])
		check(items.size() >= 6, "%s lists its details" % zone_id)
		var root: Node3D = _root(zone_id)
		check(root != null, zone_id + " builds")
		if root == null:
			continue
		for item: Dictionary in items:
			check(not str(item["node"]) in STATE_PROPS, "%s is not an anomaly state prop" % item["node"])
			var prop: Node = root.find_child(str(item["node"]), true, false)
			check(prop != null, "%s exists in %s" % [item["node"], zone_id])
			if prop == null or not RoomDetails.playable(item):
				continue
			var detail: RoomDetails = prop.get_node_or_null(RoomDetails.NODE_NAME) as RoomDetails
			check(detail != null, "%s is lookable" % item["id"])
			check_eq(prop.find_children("Interactable", "Interactable", true, false).size(), 1,
					"%s has exactly one way to use it" % prop.name)


func test_looking_opens_the_description() -> void:
	await runner.get_tree().process_frame
	var root: Node3D = _root("zone_ward_zero")
	var prop: Node = root.find_child("W0T_Bench", true, false)
	var detail: RoomDetails = prop.get_node_or_null(RoomDetails.NODE_NAME) as RoomDetails if prop != null else null
	if not RoomDetails.playable({"review_status": RoomDetails.load_data()["zones"]["zone_ward_zero"][0]["review_status"]}):
		check(detail == null, "unapproved text stays hidden in a validated build")
		return
	check(detail != null, "the bench is lookable")
	if detail == null:
		return
	detail.interactable.interact(_main.get_node("Player"))
	await runner.get_tree().process_frame
	var body: String = (_main.get_node("InfoPanel/Root/Panel/Margin/VBox/Body") as RichTextLabel).get_parsed_text()
	check("worn pale" in body, "the description shows: " + body)
	(_main.get_node("InfoPanel") as InfoPanel).close()
