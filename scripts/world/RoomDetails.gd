class_name RoomDetails
extends Node
## Things worth a closer look: E on a listed prop (a certificate, the archive
## shelves, the crash trolley) shows a short description in the info panel.
## They reward walking into rooms between objectives. Purely descriptive: no
## clues, flags, trust or save state. Entries are new story text, so each
## one plays only once Bi has approved it, or in a prototype build.
##
## Data: data/room_details.json, per zone: {id, node, title, text, review_status}.

const DATA_PATH: String = "res://data/room_details.json"
const NODE_NAME: String = "RoomDetail"
const ID_PREFIX: String = "detail:"
const APPROVED: String = "APPROVED"
const STATUSES: Array[String] = ["PENDING", "APPROVED", "REJECTED"]

static var _data: Dictionary = {}

var entry: Dictionary = {}
var interactable: Interactable = null


static func load_data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		_data = parsed if parsed is Dictionary else {"zones": {}}
	return _data


## Entries this build may show for a zone.
static func entries(zone_id: String) -> Array:
	var shown: Array = []
	for item: Dictionary in load_data().get("zones", {}).get(zone_id, []):
		if playable(item):
			shown.append(item)
	return shown


static func playable(item: Dictionary) -> bool:
	var status: String = str(item.get("review_status", "PENDING"))
	return status == APPROVED or (status != "REJECTED" and ClinicalRules.build_mode == ClinicalRules.MODE_PROTOTYPE)


## Makes each listed prop under root lookable. Props that are already usable
## (a terminal, a clue) are left alone. Returns how many were added.
static func attach(root: Node3D, zone_id: String) -> int:
	var added: int = 0
	for item: Dictionary in entries(zone_id):
		var prop: Node3D = root.find_child(str(item["node"]), true, false) as Node3D
		if prop == null or prop.has_node(NODE_NAME) or prop.find_child("Interactable", true, false) != null:
			continue
		var detail: RoomDetails = RoomDetails.new()
		detail.name = NODE_NAME
		detail.entry = item
		prop.add_child(detail)
		detail._build(prop)
		added += 1
	return added


## Problems in the data file, for the content validator and tests.
static func validate() -> Array[String]:
	var problems: Array[String] = []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if not parsed is Dictionary or not parsed.get("zones") is Dictionary:
		problems.append("%s is not valid JSON with a zones object" % DATA_PATH)
		return problems
	var seen: Dictionary = {}
	for zone_id: String in load_data().get("zones", {}):
		for item: Variant in load_data()["zones"][zone_id]:
			if not item is Dictionary:
				problems.append("%s: entry is not an object" % zone_id)
				continue
			var id: String = str(item.get("id", ""))
			for key: String in ["id", "node", "title", "text", "review_status"]:
				if str(item.get(key, "")).is_empty():
					problems.append("%s/%s: missing %s" % [zone_id, id, key])
			if not str(item.get("review_status", "")) in STATUSES:
				problems.append("%s/%s: unknown review_status" % [zone_id, id])
			if seen.has(id):
				problems.append("%s/%s: duplicate id" % [zone_id, id])
			seen[id] = true
	return problems


func _build(prop: Node3D) -> void:
	interactable = Interactable.new()
	interactable.name = "Interactable"
	interactable.interactable_id = ID_PREFIX + str(entry["id"])
	interactable.prompt = "Look at " + str(entry["title"]).to_lower()
	var aabb: AABB = ImportedInteractable.mesh_aabb(prop)
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(maxf(aabb.size.x + ImportedInteractable.PADDING, ImportedInteractable.MIN_SIZE),
			maxf(aabb.size.y + ImportedInteractable.PADDING, ImportedInteractable.MIN_SIZE),
			maxf(aabb.size.z + ImportedInteractable.PADDING, ImportedInteractable.MIN_SIZE))
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = box
	shape.position = aabb.get_center()
	interactable.add_child(shape)
	prop.add_child(interactable)
	interactable.interacted.connect(_on_looked_at)


func _on_looked_at(_interactor: Node) -> void:
	EventBus.ui_panel_requested.emit("info", {"title": str(entry["title"]), "body": str(entry["text"]), "voiced": false})
