class_name SurfaceDetail
extends RefCounted
## Gives blank flat surfaces something to show: the EHR terminals show their
## lock screen, the defibrillator its standby display, certificate frames a
## certificate and notice boards their pinned notices. The built models have
## no UVs on these faces, so each gets a thin textured quad laid over it. The
## art is drawn by tools/textures/make_surface_detail.py: generic ward signage,
## no patient names or clinical content. Purely visual; touches no game state.

const TEXTURE_DIR: String = "res://assets/textures/surface_detail/"
## Gap between the original face and the quad laid over it, in metres.
const LIFT: float = 0.0012
const NODE_PREFIX: String = "SurfaceDetail_"
## A screen's faint spill onto the desk and keyboard in front of it.
const GLOW_COLOR: Color = Color("7fc4cf")
const GLOW_ENERGY: float = 0.25
const GLOW_RANGE: float = 1.1

## mesh: part of the mesh name; material: the surface it covers; art: texture;
## screen: lit from within; both: also on the back face; over_mesh: sit in
## front of everything on the mesh (a board's pinned papers), not just the face.
const RULES: Array[Dictionary] = [
	{"mesh": "Terminal_EHR_Screen", "material": "M_Emissive_Screen", "art": "ehr_lock_screen", "screen": true, "both": true},
	{"mesh": "DefibScreen", "material": "M_Emissive_Screen", "art": "defib_standby", "screen": true, "both": true},
	{"mesh": "Frame_Certificate", "material": "M_Paper", "art": "certificate_training"},
	{"mesh": "NoticeBoard", "material": "M_Acoustic_Fabric", "art": "notice_board_ward", "over_mesh": true},
]

## The art is modern ward signage, so the closed historic wing and Ward Zero
## keep their own bare boards and frames.
const PERIOD_ZONES: Array[String] = ["zone_historic_sublevel", "zone_ward_zero"]
## A prop whose name contains one of these stays as modelled (a terminal that
## is switched off shows no lock screen).
const SKIP_PROP_MARKERS: Array[String] = ["_Offline"]

static var _materials: Dictionary = {}


## Lays the art over every matching surface under root. Safe to call twice.
## zone_id, when given, leaves the period zones untouched.
static func apply(root: Node, zone_id: String = "") -> int:
	if zone_id in PERIOD_ZONES:
		return 0
	var added: int = 0
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or String(mesh.name).begins_with(NODE_PREFIX) or mesh.has_node(NODE_PREFIX + "0"):
			continue
		if _skipped(mesh, root):
			continue
		var rule: Dictionary = _rule_for(mesh)
		if rule.is_empty():
			continue
		added += _cover(mesh, rule)
	return added


static func _skipped(mesh: Node, root: Node) -> bool:
	var node: Node = mesh.get_parent()
	while node != null and node != root:
		for marker: String in SKIP_PROP_MARKERS:
			if String(node.name).contains(marker):
				return true
		node = node.get_parent()
	return false


static func _rule_for(mesh: MeshInstance3D) -> Dictionary:
	var mesh_name: String = String(mesh.name)
	for rule: Dictionary in RULES:
		if mesh_name.contains(rule["mesh"]):
			return rule
	return {}


static func _cover(mesh: MeshInstance3D, rule: Dictionary) -> int:
	var count: int = 0
	for surface: int in mesh.mesh.get_surface_count():
		var material: Material = mesh.mesh.surface_get_material(surface)
		if material == null or material.resource_name != rule["material"]:
			continue
		var box: AABB = _surface_box(mesh.mesh, surface)
		# Only faces that are flat in local Z (wall-mounted fronts, glTF +Z).
		if box.size.z > minf(box.size.x, box.size.y) * 0.2:
			continue
		var front: float = box.end.z
		if rule.get("over_mesh", false):
			front = mesh.mesh.get_aabb().end.z
		var centre: Vector3 = box.get_center()
		var faces: Array[float] = [front + LIFT]
		if rule.get("both", false):
			faces.append(box.position.z - LIFT)
		for z: float in faces:
			var quad: MeshInstance3D = MeshInstance3D.new()
			var plane: QuadMesh = QuadMesh.new()
			plane.size = Vector2(box.size.x, box.size.y)
			quad.mesh = plane
			quad.material_override = _material(rule)
			quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			quad.name = NODE_PREFIX + str(count)
			quad.position = Vector3(centre.x, centre.y, z)
			if z < centre.z:
				quad.rotation.y = PI
			mesh.add_child(quad)
			if rule.get("screen", false) and count == 0:
				_add_glow(quad)
			count += 1
	return count


## Assumes the first face is the one people look at (the front).
static func _add_glow(quad: MeshInstance3D) -> void:
	var glow: OmniLight3D = OmniLight3D.new()
	glow.name = "Glow"
	glow.light_color = GLOW_COLOR
	glow.light_energy = GLOW_ENERGY
	glow.omni_range = GLOW_RANGE
	glow.shadow_enabled = false
	glow.light_specular = 0.1
	glow.position = Vector3(0, 0, 0.25)
	quad.add_child(glow)


static func _surface_box(mesh: Mesh, surface: int) -> AABB:
	var vertices: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
	var box: AABB = AABB(vertices[0], Vector3.ZERO)
	for vertex: Vector3 in vertices:
		box = box.expand(vertex)
	return box


static func _material(rule: Dictionary) -> StandardMaterial3D:
	var art: String = rule["art"]
	if _materials.has(art):
		return _materials[art]
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.resource_name = "M_SurfaceDetail_" + art
	material.albedo_texture = load(TEXTURE_DIR + art + ".png")
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if rule.get("screen", false):
		# A backlit panel: unaffected by room light, a touch below full white.
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Color(0.82, 0.82, 0.82)
	else:
		material.roughness = 0.92
	_materials[art] = material
	return material
