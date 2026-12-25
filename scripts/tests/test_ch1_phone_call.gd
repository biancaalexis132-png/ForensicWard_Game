extends TestCase
## Chapter 1 phone call: once Elias's note is saved, the nursing-station phone
## rings with a caller who says she is his sister. Sharing his care or
## confirming he is here is refused with feedback; taking a message or asking
## her to call back closes the call, and Naomi thanks you for the message.

const MAIN_SCENE: String = "res://scenes/main/Main.tscn"
const PHONE: String = "NS_Phone"
const ELIAS: String = "pt_elias_ward"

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


func _director() -> ChapterDirector:
	return _main.get_node("ChapterDirector")


func _use_phone() -> void:
	var phone: ImportedInteractable = (_main.get_node("World") as AuthoredWorld).get_interactable(PHONE)
	check(phone != null, "the phone is usable")
	if phone != null:
		phone.interactable.interact(_main.get_node("Player"))


func _choose(text: String) -> void:
	for button: Node in _main.get_node("InfoPanel").find_children("*", "Button", true, false):
		if text in button.text:
			button.pressed.emit()
			return
	check(false, "displayed choice missing: " + text)


func _body() -> String:
	return (_main.get_node("InfoPanel/Root/Panel/Margin/VBox/Body") as RichTextLabel).get_parsed_text()


func _close() -> void:
	(_main.get_node("InfoPanel") as InfoPanel).close()


func _save_note() -> void:
	PatientManager.save_note(ELIAS, [] as Array[String], [] as Array[String], "Assessment documented.")
	await runner.get_tree().process_frame


func test_the_phone_is_quiet_before_the_note() -> void:
	await runner.get_tree().process_frame
	_use_phone()
	await runner.get_tree().process_frame
	check("quiet" in _body(), "nothing to answer yet: " + _body())
	_close()


func test_refused_answers_keep_the_call_open() -> void:
	await runner.get_tree().process_frame
	await _save_note()
	_use_phone()
	await runner.get_tree().process_frame
	check("sister" in _body(), "the caller: " + _body())
	_choose("Tell her how today's assessment went")
	await runner.get_tree().process_frame
	check("can't verify" in _body(), "sharing care is refused")
	_close()
	_use_phone()
	await runner.get_tree().process_frame
	_choose("Confirm he's here")
	await runner.get_tree().process_frame
	check("can't confirm whether he is here" in _body(), "confirming presence is refused")
	_close()
	check(not _director().has_flag("ch1_phone_message_taken") and not _director().has_flag("ch1_phone_call_back"), "the call stays open")


func test_taking_a_message_closes_the_call_and_naomi_remembers() -> void:
	await runner.get_tree().process_frame
	await _save_note()
	_use_phone()
	await runner.get_tree().process_frame
	_choose("Take her name and number")
	await runner.get_tree().process_frame
	_close()
	check(_director().has_flag("ch1_phone_message_taken"), "message taken")
	_use_phone()
	await runner.get_tree().process_frame
	check("quiet now" in _body(), "the call is over: " + _body())
	_close()
	var lines: Array = ContentRegistry.get_story("ch1").get("staff_lines", []).filter(
			func(line: Dictionary) -> bool: return line["when"] == {"flag": "ch1_phone_message_taken"})
	check_eq(lines.size(), 1, "Naomi has a line for it")


func test_asking_to_call_back_also_closes_it() -> void:
	await runner.get_tree().process_frame
	await _save_note()
	_use_phone()
	await runner.get_tree().process_frame
	_choose("Ask her to call back")
	await runner.get_tree().process_frame
	_close()
	check(_director().has_flag("ch1_phone_call_back"), "call back recorded")
	check(not _director().has_flag("ch1_phone_message_taken"), "no message taken")


func test_naomi_follows_up_in_chapter_two_once_approved() -> void:
	check_eq(Acknowledgements.validate(), [] as Array[String], "acknowledgements valid")
	var lines: Array = Acknowledgements.lines().filter(
			func(line: Dictionary) -> bool: return str(line["id"]).begins_with("ack_ch1_phone_"))
	check_eq(lines.size(), 2, "one follow-up for each way the call ended")
	var approved: Array = []
	for line: Dictionary in lines:
		check(not bool(line.get("approved", true)), "gated until Bi approves: " + str(line["id"]))
		var copy: Dictionary = line.duplicate(true)
		copy["approved"] = true
		approved.append(copy)
	Acknowledgements.override(approved)
	await runner.get_tree().process_frame
	await _save_note()
	_use_phone()
	await runner.get_tree().process_frame
	_choose("Ask her to call back")
	await runner.get_tree().process_frame
	_close()
	check(_director().start_chapter("ch2"), "chapter 2")
	check_eq(str(Acknowledgements.pending(_director(), "staff_bennett").get("id", "")), "ack_ch1_phone_call_back",
			"Naomi remembers how the call ended")
	Acknowledgements.reload()
