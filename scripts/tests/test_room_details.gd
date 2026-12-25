extends TestCase
## Room details: listed props get a "Look at" prompt that opens a short
## description; nothing already usable is taken over; looking changes no
## game state; unapproved text never plays in a validated build.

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


func _details() -> Array[RoomDetails]:
	var found: Array[RoomDetails] = []
	for node: Node in _main.get_node("World").find_children(RoomDetails.NODE_NAME, "RoomDetails", true, false):
		found.append(node)
	return found


func test_data_is_valid() -> void:
	check_eq(RoomDetails.validate(), [] as Array[String], "room_details.json is valid")


func test_every_listed_prop_exists_in_the_clinical_wing() -> void:
	await runner.get_tree().process_frame
	check(RoomDetails.entries("zone_clinical_wing").size() >= 12, "the clinical wing lists its details")
	var ids: Array = _details().map(func(d: RoomDetails) -> String: return str(d.entry["id"]))
	var world: AuthoredWorld = _main.get_node("World") as AuthoredWorld
	for item: Dictionary in RoomDetails.entries("zone_clinical_wing"):
		# A prop the chapter already makes usable keeps its own interaction, and
		# RoomDetails leaves it alone by design (for example a story terminal).
		var usable: bool = world.get_interactable(item["node"]) != null
		check(item["id"] in ids or usable, "%s is lookable or already usable (node %s)" % [item["id"], item["node"]])


func test_usable_props_are_left_alone() -> void:
	await runner.get_tree().process_frame
	for detail: RoomDetails in _details():
		var prop: Node = detail.get_parent()
		var interactables: Array = prop.find_children("Interactable", "Interactable", true, false)
		check_eq(interactables.size(), 1, "%s has exactly one way to use it" % prop.name)
		check(not detail.entry["node"] in ["NS_NoticeBoard", "OF_Terminal_EHR", "NS_Terminal_EHR", "OF_Document_TransferSummary"],
				"%s is not a story prop" % detail.entry["node"])


func test_looking_opens_the_description_and_changes_nothing() -> void:
	await runner.get_tree().process_frame
	var detail: RoomDetails = null
	for candidate: RoomDetails in _details():
		if candidate.entry["id"] == "archive_boxes":
			detail = candidate
	check(detail != null, "the archive boxes are lookable")
	if detail == null:
		return
	check_eq(detail.interactable.get_prompt(), "Look at archive boxes", "prompt")
	var opened: Array = []
	var on_panel: Callable = func(panel_id: String, data: Dictionary) -> void: opened.append([panel_id, data])
	EventBus.ui_panel_requested.connect(on_panel)
	var before: Dictionary = SaveManager.capture_state()
	detail.interactable.interact(_main.get_node("Player"))
	EventBus.ui_panel_requested.disconnect(on_panel)
	check_eq(opened.size(), 1, "one panel opens")
	if opened.size() == 1:
		check_eq(opened[0][0], "info", "the info panel")
		check_eq(opened[0][1]["title"], "Archive boxes", "titled")
		check(str(opened[0][1]["body"]).begins_with("Boxes are shelved"), "with the description")
	await runner.get_tree().process_frame
	var panel: InfoPanel = _main.get_node_or_null("InfoPanel") as InfoPanel
	if panel != null:
		panel.close()
	check_eq(SaveManager.capture_state(), before, "looking changes no game state")


func test_unapproved_text_stays_out_of_validated_builds() -> void:
	var saved: String = ClinicalRules.build_mode
	ClinicalRules.build_mode = ClinicalRules.MODE_VALIDATED
	check(not RoomDetails.playable({"review_status": "PENDING"}), "pending text is off in a validated build")
	check(RoomDetails.playable({"review_status": "APPROVED"}), "approved text plays")
	ClinicalRules.build_mode = ClinicalRules.MODE_PROTOTYPE
	check(RoomDetails.playable({"review_status": "PENDING"}), "pending text plays in a prototype build for review")
	check(not RoomDetails.playable({"review_status": "REJECTED"}), "rejected text never plays")
	ClinicalRules.build_mode = saved
