extends TestCase
## The player carries a torch for the closed historic wing and Ward Zero:
## F switches it on down there, it refuses upstairs, it goes off on the way
## back up, a hint names the key once, and nothing is saved.

const MAIN_SCENE: String = "res://scenes/main/Main.tscn"

var _main: Main
var _notes: Array[String] = []


func before_each() -> void:
	super.before_each()
	_notes.clear()
	_main = load(MAIN_SCENE).instantiate()
	runner.add_child(_main)
	EventBus.notification_requested.connect(_on_note)


func after_each() -> void:
	EventBus.notification_requested.disconnect(_on_note)
	AudioDirector.cancel_pending_events()
	if is_instance_valid(_main):
		_main.free()
	super.after_each()


func _on_note(text: String) -> void:
	_notes.append(text)


func _torch() -> PlayerTorch:
	return (_main.get_node("Player") as FirstPersonController).get_torch()


func _enter(zone_id: String) -> void:
	var director: ZoneDirector = _main.get_node("ZoneDirector") as ZoneDirector
	var previous: String = director.current_zone_id
	director.current_zone_id = zone_id
	EventBus.zone_changed.emit(zone_id, previous)


func _press_f() -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = PlayerTorch.ACTION
	event.pressed = true
	(_main.get_node("Player") as FirstPersonController)._unhandled_input(event)


func test_f_is_the_torch_key() -> void:
	check(InputMap.has_action(PlayerTorch.ACTION), "a torch action exists")
	var keys: Array = InputMap.action_get_events(PlayerTorch.ACTION).filter(func(e: InputEvent) -> bool:
		return e is InputEventKey and (e as InputEventKey).physical_keycode == KEY_F)
	check_eq(keys.size(), 1, "bound to F")


func test_the_torch_starts_off_and_refuses_upstairs() -> void:
	await runner.get_tree().process_frame
	var torch: PlayerTorch = _torch()
	check(torch != null, "the player has a torch")
	check(not torch.is_on(), "it starts off")
	_enter("zone_clinical_wing")
	_press_f()
	check(not torch.is_on(), "no torch on the ward")
	check(PlayerTorch.UNAVAILABLE in _notes, "the player is told why")


func test_the_torch_works_downstairs_and_goes_off_upstairs() -> void:
	await runner.get_tree().process_frame
	var torch: PlayerTorch = _torch()
	for zone_id: String in PlayerTorch.ZONES:
		_enter(zone_id)
		_press_f()
		check(torch.is_on(), "on in " + zone_id)
		await runner.get_tree().process_frame
		var camera: Camera3D = torch.get_parent() as Camera3D
		check(torch.global_position.distance_to(camera.global_position) < 0.6, "held near the camera")
		_enter("zone_clinical_wing")
		check(not torch.is_on(), "off again upstairs from " + zone_id)


func test_the_hint_shows_once() -> void:
	await runner.get_tree().process_frame
	_enter("zone_historic_sublevel")
	_enter("zone_clinical_wing")
	_enter("zone_ward_zero")
	check_eq(_notes.count(PlayerTorch.HINT), 1, "one hint a session")


func test_one_torch_and_no_save_state() -> void:
	await runner.get_tree().process_frame
	var camera: Camera3D = _torch().get_parent() as Camera3D
	check_eq(PlayerTorch.attach(camera), _torch(), "attach reuses the torch")
	check_eq(camera.get_children().filter(func(n: Node) -> bool: return n is PlayerTorch).size(), 1, "one torch")
	var before: Dictionary = SaveManager.capture_state()
	_enter("zone_historic_sublevel")
	_press_f()
	var after: Dictionary = SaveManager.capture_state()
	after.erase("zones")
	before.erase("zones")
	after.erase("time")
	before.erase("time")
	check_eq(after.keys(), before.keys(), "no new save state")
