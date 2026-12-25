class_name ObjectiveCompass
extends Control
## A small gold pointer at the top of the screen that turns toward the current
## objective, for a player who has lost the thread. It shows for a few seconds
## when a new objective arrives, then stays out of the way; it comes back only
## after a long stretch without progress. It hides while a panel is open, once
## the player is close, and when the objective is on another floor (the map
## says so). Reads FloorPlan and the camera only; owns no game state.

## Seconds the pointer shows after a new objective.
const INTRO_SECONDS: float = 8.0
## Seconds without a new objective before the pointer offers help again.
const STUCK_SECONDS: float = 75.0
## Closer than this the objective is in reach and the pointer hides.
const NEAR_METRES: float = 2.5
const REFRESH_SECONDS: float = 0.25
const ARROW_RADIUS: float = 15.0

## Main (World, Player, ZoneDirector). HUD sets it; null in a bare HUD.
var main: Node = null
## Where the objective is relative to the view: 0 ahead, positive to the right.
var heading_degrees: float = 0.0
## Metres to the objective on the floor plan; -1 when it has no place here.
var distance_m: float = -1.0
## The room or object named on the pointer.
var place: String = ""

var _since_change: float = 0.0
var _world_visible: bool = true
var _refresh: float = REFRESH_SECONDS
var _target: Vector2 = Vector2.ZERO
var _label: Label


func _ready() -> void:
	name = "ObjectiveCompass"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 0.5
	anchor_right = 0.5
	offset_left = -220.0
	offset_right = 220.0
	offset_top = 18.0
	offset_bottom = 92.0
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.anchor_right = 1.0
	_label.offset_top = 40.0
	_label.offset_bottom = 70.0
	_label.add_theme_font_size_override("font_size", 18)
	_label.add_theme_color_override("font_color", SpatialMap.OBJECTIVE)
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_label.add_theme_constant_override("outline_size", 6)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	visible = false
	EventBus.objective_changed.connect(func(_id: String, _text: String) -> void: restart())
	EventBus.game_loaded.connect(func(_slot: int) -> void: restart())


## A new objective (or a loaded game): show the way for a few seconds.
func restart() -> void:
	_since_change = 0.0
	_refresh = REFRESH_SECONDS


## Panels and menus hide the pointer and pause the no-progress clock.
func set_world_visible(shown: bool) -> void:
	_world_visible = shown
	if not shown:
		visible = false


## True while the pointer would offer help: just after a new objective, or
## after a long stretch without one.
func wants_to_show() -> bool:
	return _since_change < INTRO_SECONDS or _since_change >= STUCK_SECONDS


func _process(delta: float) -> void:
	if not _world_visible:
		return
	_since_change += delta
	if not wants_to_show():
		visible = false
		return
	_refresh += delta
	if _refresh >= REFRESH_SECONDS:
		_refresh = 0.0
		_locate()
	_aim()
	var shown: bool = distance_m > NEAR_METRES
	if shown != visible:
		visible = shown
	queue_redraw()


## Finds the objective on this floor (the same star the map shows).
func _locate() -> void:
	distance_m = -1.0
	place = ""
	if main == null or not main.has_node("ZoneDirector") or not main.has_node("Player"):
		return
	var director: ChapterDirector = get_tree().get_first_node_in_group(ChapterDirector.GROUP) as ChapterDirector
	if director == null:
		return
	var plan: Dictionary = FloorPlan.snapshot(main.get_node("World"), main.get_node("Player"), main.get_node("ZoneDirector"), director)
	var objective: Dictionary = plan.get("objective", {})
	if not objective.has("position"):
		return
	_target = objective["position"]
	var room: String = str(objective.get("room", ""))
	place = room if not room.is_empty() else str(objective.get("label", ""))
	distance_m = 0.0


## Turns the pointer from the current view; distance from the camera.
func _aim() -> void:
	if place.is_empty():
		distance_m = -1.0
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		distance_m = -1.0
		return
	var eye: Vector3 = camera.global_position
	distance_m = Vector2(eye.x, eye.z).distance_to(_target)
	var local: Vector3 = camera.global_transform.affine_inverse() * Vector3(_target.x, eye.y, _target.y)
	heading_degrees = rad_to_deg(atan2(local.x, -local.z))
	_label.text = "%s · %d m" % [place, roundi(distance_m)]


func _draw() -> void:
	var centre: Vector2 = Vector2(size.x * 0.5, 20.0)
	draw_circle(centre, ARROW_RADIUS + 5.0, Color(0, 0, 0, 0.45))
	var turn: float = deg_to_rad(heading_degrees)
	var tip: Vector2 = centre + Vector2(0, -ARROW_RADIUS).rotated(turn)
	var left: Vector2 = centre + Vector2(-ARROW_RADIUS * 0.7, ARROW_RADIUS * 0.75).rotated(turn)
	var notch: Vector2 = centre + Vector2(0, ARROW_RADIUS * 0.3).rotated(turn)
	var right: Vector2 = centre + Vector2(ARROW_RADIUS * 0.7, ARROW_RADIUS * 0.75).rotated(turn)
	draw_colored_polygon(PackedVector2Array([tip, right, notch, left]), SpatialMap.OBJECTIVE)
