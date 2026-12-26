class_name WardLighting
extends Node
## Lights the clinical wing for the shift. By day the office and archive are a
## little warmer than the corridor. At night the ward goes to its night setting:
## every other corridor panel stays on, the nursing station stays bright and
## warm, offices and patient rooms drop low, and the ambient fill turns cool.
## Rooms are told apart by the environment scene a light belongs to; scenes not
## listed in data/ward_lighting.json (the historic wing, Ward Zero) are never
## touched; while the player is down there the ambient fill dims and a thin haze
## comes in (the "period" profile). Flickering lights keep their pattern; only their level follows the room. Cosmetic only.

const DATA_PATH: String = "res://data/ward_lighting.json"
const BASE_ENERGY: StringName = &"ward_lighting_energy"
const BASE_COLOR: StringName = &"ward_lighting_color"
const SCAN_SECONDS: float = 0.5
const PANEL_MATERIAL: String = "M_Emissive_LightPanel"

var _data: Dictionary = {}
var _environment: Environment = null
var _shift: String = ""
var _known: int = -1
var _scan: float = 0.0
var _zone: String = ""
var _fog_built: Dictionary = {}


func _ready() -> void:
	name = "WardLighting"
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	_data = parsed if parsed is Dictionary else {}
	EventBus.shift_changed.connect(func(_day: int, _s: String) -> void: apply())
	EventBus.game_loaded.connect(func(_slot: int) -> void: apply())
	EventBus.zone_changed.connect(func(zone_id: String, _previous: String) -> void:
		_zone = zone_id
		apply())
	apply.call_deferred()


## True while the player is in the closed historic wing or Ward Zero.
func in_period_zone() -> bool:
	return _zone in _data.get("period", {}).get("zones", [])


## Profile for the current shift: "day" or "night".
func profile_name() -> String:
	return "night" if TimeManager.get_shift() == "night" else "day"


func _process(delta: float) -> void:
	# Zones stream in and out; relight when the set of lights changes.
	_scan += delta
	if _scan < SCAN_SECONDS:
		return
	_scan = 0.0
	var world: AuthoredWorld = get_parent() as AuthoredWorld
	if world != null and world.get_lights().size() != _known:
		apply()


## Applies the current shift's profile to every light and the ambient fill.
func apply() -> void:
	var world: AuthoredWorld = get_parent() as AuthoredWorld
	if world == null or not is_inside_tree():
		return
	_shift = profile_name()
	var profile: Dictionary = _data.get(_shift, {})
	var scenes: Dictionary = profile.get("scenes", {})
	var lights: Array[Light3D] = world.get_lights()
	_known = lights.size()
	for light: Light3D in lights:
		if not is_instance_valid(light):
			continue
		var scene: String = scene_of(light)
		var rule: Dictionary = scenes.get(scene, {})
		if light is FlickerLight:
			# Its flicker pattern is its own; only its overall level follows the room.
			var flicker: FlickerLight = light as FlickerLight
			if not flicker.has_meta(BASE_ENERGY):
				flicker.set_meta(BASE_ENERGY, flicker.base_energy)
			flicker.base_energy = float(flicker.get_meta(BASE_ENERGY)) * float(rule.get("energy", 1.0))
			continue
		if not light.has_meta(BASE_ENERGY):
			light.set_meta(BASE_ENERGY, light.light_energy)
			light.set_meta(BASE_COLOR, light.light_color)
		var energy: float = float(light.get_meta(BASE_ENERGY)) * float(rule.get("energy", 1.0))
		light.light_energy = energy
		light.visible = energy > 0.0
		var base: Color = light.get_meta(BASE_COLOR)
		light.light_color = base * Color(str(rule["color"])) if rule.has("color") else base
	_apply_panels(world, scenes)
	_apply_ambient(world, profile)


## The environment scene (ENV_*) a light belongs to, or "".
static func scene_of(node: Node) -> String:
	var at: Node = node
	while at != null:
		# The scene root, not one of its meshes (ENV_..._Ceiling).
		if String(at.name).begins_with("ENV_") and not at is MeshInstance3D:
			return String(at.name)
		at = at.get_parent()
	return ""


## The glowing ceiling panels follow their room's lights, so a dimmed room
## doesn't keep bright panels overhead.
func _apply_panels(world: Node, scenes: Dictionary) -> void:
	for mesh: MeshInstance3D in world.find_children("*_Ceiling", "MeshInstance3D", true, false):
		var scene: String = scene_of(mesh)
		if mesh.mesh == null or scene.is_empty():
			continue
		var rule: Dictionary = scenes.get(scene, {})
		for surface: int in mesh.mesh.get_surface_count():
			var source: Material = mesh.mesh.surface_get_material(surface)
			if source == null or source.resource_name != PANEL_MATERIAL or not source is BaseMaterial3D:
				continue
			var panel: BaseMaterial3D = mesh.get_surface_override_material(surface) as BaseMaterial3D
			if panel == null:
				panel = (source as BaseMaterial3D).duplicate() as BaseMaterial3D
				mesh.set_surface_override_material(surface, panel)
			var built: BaseMaterial3D = source as BaseMaterial3D
			var level: float = float(rule.get("panel", rule.get("energy", 1.0)))
			var tint: Color = Color(str(rule["color"])) if rule.has("color") else Color.WHITE
			# The panels are unshaded (albedo is what shows); emission covers shaded builds.
			var dimmed: Color = built.albedo_color * tint
			panel.albedo_color = Color(dimmed.r * level, dimmed.g * level, dimmed.b * level, built.albedo_color.a)
			panel.emission_energy_multiplier = built.emission_energy_multiplier * level
			panel.emission = built.emission * tint


func _apply_ambient(world: Node, profile: Dictionary) -> void:
	if _environment == null:
		var holder: WorldEnvironment = world.get_node_or_null("WorldEnvironment") as WorldEnvironment
		if holder == null or holder.environment == null:
			return
		# A copy: the scene's Environment is shared by every instance.
		holder.environment = holder.environment.duplicate()
		_environment = holder.environment
	if _fog_built.is_empty():
		_fog_built = {"enabled": _environment.fog_enabled, "density": _environment.fog_density,
				"color": _environment.fog_light_color}
	# Down in the basement the fill and haze are the basement's, by day or night.
	var period: Dictionary = _data.get("period", {})
	var fill: Dictionary = period if in_period_zone() else profile
	_environment.ambient_light_energy = float(fill.get("ambient_energy", 0.3))
	_environment.ambient_light_color = Color(str(fill.get("ambient_color", "#9ea8ad")))
	if in_period_zone():
		_environment.fog_enabled = true
		_environment.fog_density = float(period.get("fog_density", 0.04))
		_environment.fog_light_color = Color(str(period.get("fog_color", "#2e3330")))
	else:
		_environment.fog_enabled = bool(_fog_built["enabled"])
		_environment.fog_density = float(_fog_built["density"])
		_environment.fog_light_color = _fog_built["color"]
