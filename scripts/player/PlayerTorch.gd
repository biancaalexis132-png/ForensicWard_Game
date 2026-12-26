class_name PlayerTorch
extends SpotLight3D
## PlayerTorch: a hand torch for the closed historic wing and Ward Zero.
##
## Those rooms have been shut for decades and are lit only by their own
## period fittings, so the player carries a torch down there (F, the "torch"
## action). It works only in those zones, goes off by itself on the way back
## up to the clinical wing, and lags a little behind the camera so the beam
## feels held. The first time the player reaches the basement each session a
## hint names the key. Nothing is saved: the torch starts off after a load.
##
## The torch is a light, not a sensor: it reveals nothing that is not already
## there, and it never changes an anomaly, a clue or a patient.

const ACTION: String = "torch"
const ZONES: Array[String] = ["zone_historic_sublevel", "zone_ward_zero"]
const HINT: String = "Press F for your torch"
const UNAVAILABLE: String = "You only need the torch in the closed wing"
const SWAY_RATE: float = 9.0

var hint_shown: bool = false

var _camera: Camera3D = null


func _init() -> void:
	name = "Torch"
	visible = false
	light_color = Color(1.0, 0.93, 0.8)
	light_energy = 2.4
	spot_range = 11.0
	spot_angle = 26.0
	spot_angle_attenuation = 1.6
	spot_attenuation = 1.2
	shadow_enabled = true
	shadow_bias = 0.05
	light_specular = 0.35
	# Follows the camera itself (see _process) so it can lag behind it.
	top_level = true


## Adds a torch to `camera` once; returns it.
static func attach(camera: Camera3D) -> PlayerTorch:
	for child: Node in camera.get_children():
		if child is PlayerTorch:
			return child
	var torch: PlayerTorch = PlayerTorch.new()
	camera.add_child(torch)
	return torch


func _ready() -> void:
	_camera = get_parent() as Camera3D
	_snap()
	EventBus.zone_changed.connect(_on_zone_changed)


func is_on() -> bool:
	return visible


func available() -> bool:
	return current_zone() in ZONES


func current_zone() -> String:
	var director: Node = get_tree().get_first_node_in_group(ZoneDirector.GROUP) if is_inside_tree() else null
	return str(director.get("current_zone_id")) if director != null else ""


## Switches the torch on or off. Returns whether it is on afterwards.
func toggle() -> bool:
	if visible:
		set_on(false)
	elif available():
		set_on(true)
	else:
		EventBus.notification_requested.emit(UNAVAILABLE)
	return visible


func set_on(on: bool) -> void:
	if on == visible:
		return
	visible = on
	if on:
		_snap()


func _process(delta: float) -> void:
	if _camera == null or not visible:
		return
	var target: Transform3D = _beam_transform()
	var weight: float = 1.0 if Settings.get_value("reduce_motion") else minf(delta * SWAY_RATE, 1.0)
	global_transform = global_transform.interpolate_with(target, weight)


func _snap() -> void:
	if _camera != null and _camera.is_inside_tree():
		global_transform = _beam_transform()


## Held at the right hip, pointing where the player looks.
func _beam_transform() -> Transform3D:
	var basis: Basis = _camera.global_transform.basis
	var origin: Vector3 = _camera.global_position + basis * Vector3(0.18, -0.22, -0.1)
	return Transform3D(basis, origin)


func _on_zone_changed(zone_id: String, _previous_zone_id: String) -> void:
	if zone_id in ZONES:
		if not hint_shown:
			hint_shown = true
			EventBus.notification_requested.emit(HINT)
	else:
		set_on(false)
