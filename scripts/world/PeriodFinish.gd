class_name PeriodFinish
extends RefCounted
## Makes the closed historic wing and Ward Zero look closed: wall, floor and
## ceiling finishes get a damp-stained, darker version of the shared grain,
## and dust drifts in the light under each lamp. The basement's own lights,
## flicker patterns and anomaly states are left exactly as built. Cosmetic
## only; touches no game state. Texture: tools/textures/make_period_grime.py.

const PERIOD_ZONES: Array[String] = ["zone_historic_sublevel", "zone_ward_zero"]
const GRIME_PATH: String = "res://assets/textures/period_finish/grime.png"
## The grime tile is four grain tiles across, so the grain keeps its size.
const UV_SCALE: float = 0.175
## How much darker and greyer the aged finishes are than the ones upstairs.
const AGE_TINT: Color = Color(0.8, 0.8, 0.74)
const DUST_NAME: String = "PeriodDust"
const DUST_AMOUNT: int = 20

static var _materials: Dictionary = {}
static var _grime: Texture2D = null
static var _dust_mesh: QuadMesh = null


static func is_period_zone(zone_id: String) -> bool:
	return zone_id in PERIOD_ZONES


## Ages the finishes and adds dust under root when zone_id is a period zone.
## Runs after EnvironmentFinish. Safe to call twice. Returns surfaces aged.
static func apply(root: Node, zone_id: String) -> int:
	if not is_period_zone(zone_id):
		return 0
	if _grime == null:
		_grime = load(GRIME_PATH)
	var aged: int = 0
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		for surface: int in mesh.mesh.get_surface_count():
			var current: StandardMaterial3D = mesh.get_active_material(surface) as StandardMaterial3D
			# Only the finishes EnvironmentFinish gave the shared grain.
			if current == null or not current.uv1_triplanar or current.albedo_texture == null \
					or current.albedo_texture == _grime or current.albedo_texture.resource_path.find("environment_finish") == -1:
				continue
			mesh.set_surface_override_material(surface, _aged(current))
			aged += 1
	for light: Light3D in root.find_children("*", "Light3D", true, false):
		_add_dust(light)
	return aged


static func _aged(source: StandardMaterial3D) -> StandardMaterial3D:
	var key: String = str(source.get_instance_id())
	if not _materials.has(key):
		var material: StandardMaterial3D = source.duplicate() as StandardMaterial3D
		material.albedo_texture = _grime
		material.albedo_color = source.albedo_color * AGE_TINT
		material.uv1_scale = Vector3.ONE * UV_SCALE
		material.roughness = minf(1.0, source.roughness + 0.1)
		material.resource_name = source.resource_name + "_Period"
		_materials[key] = material
	return _materials[key]


## Slow pale motes in the lamp's light, below it, where they catch it.
static func _add_dust(light: Light3D) -> void:
	if light.has_node(DUST_NAME):
		return
	if _dust_mesh == null:
		_dust_mesh = QuadMesh.new()
		_dust_mesh.size = Vector2(0.008, 0.008)
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.resource_name = "M_PeriodDust"
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		material.vertex_color_use_as_albedo = true
		material.albedo_color = Color(1.0, 0.95, 0.85, 0.3)
		_dust_mesh.material = material
	var dust: CPUParticles3D = CPUParticles3D.new()
	dust.name = DUST_NAME
	dust.amount = DUST_AMOUNT
	dust.lifetime = 9.0
	dust.preprocess = 9.0
	dust.mesh = _dust_mesh
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(0.9, 0.6, 0.9)
	dust.direction = Vector3(0.0, -1.0, 0.0)
	dust.spread = 180.0
	dust.initial_velocity_min = 0.005
	dust.initial_velocity_max = 0.03
	dust.gravity = Vector3(0.0, -0.004, 0.0)
	dust.scale_amount_min = 0.6
	dust.scale_amount_max = 1.4
	var fade: Gradient = Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.25, Color(1, 1, 1, 1))
	fade.add_point(0.75, Color(1, 1, 1, 1))
	dust.color_ramp = fade
	light.add_child(dust)
	# Straight down from the lamp, whatever way the light itself points.
	dust.top_level = true
	dust.global_transform = Transform3D(Basis(), light.global_position + Vector3(0.0, -0.9, 0.0))
