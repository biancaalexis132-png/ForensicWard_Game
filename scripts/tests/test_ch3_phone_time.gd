extends TestCase
## Chapter 3 phone time: after the formal debrief, the player's phone is eleven
## minutes behind the ward. At the interview room clock they choose to log it
## for Hale, check it against the EHR, or reset it. Every choice closes the
## moment; only logging it gives Hale a line now and an acknowledgement in
## Chapter 4 (pending Bi's approval, so gated).

const MAIN_SCENE: String = "res://scenes/main/Main.tscn"
const CLOCK: String = "IR_Clock"

var _main: Main


func before_each() -> void:
	super.before_each()
	Acknowledgements.reload()
	_main = load(MAIN_SCENE).instantiate()
	runner.add_child(_main)


func after_each() -> void:
	AudioDirector.cancel_pending_events()
	Acknowledgements.reload()
	if is_instance_valid(_main):
		_main.free()
	super.after_each()


func _director() -> ChapterDirector:
	return _main.get_node("ChapterDirector")


func _to_chapter3() -> void:
	check(_director().start_chapter("ch2"), "chapter 2")
	check(_director().start_chapter("ch3"), "chapter 3")
	await runner.get_tree().process_frame


func _use_clock() -> void:
	var clock: ImportedInteractable = (_main.get_node("World") as AuthoredWorld).get_interactable(CLOCK)
	check(clock != null, "the interview room clock is usable")
	if clock != null:
		clock.interactable.interact(_main.get_node("Player"))
	await runner.get_tree().process_frame


func _choose(text: String) -> void:
	for button: Node in _main.get_node("InfoPanel").find_children("*", "Button", true, false):
		if text in button.text:
			button.pressed.emit()
			await runner.get_tree().process_frame
			return
	check(false, "displayed choice missing: " + text)


func _body() -> String:
	return (_main.get_node("InfoPanel/Root/Panel/Margin/VBox/Body") as RichTextLabel).get_parsed_text()


func _close() -> void:
	(_main.get_node("InfoPanel") as InfoPanel).close()


func test_the_clock_is_plain_before_the_debrief() -> void:
	await _to_chapter3()
	await _use_clock()
	check("ticks above" in _body(), "nothing to notice yet: " + _body())
	_close()


func test_logging_it_gives_hale_a_line() -> void:
	await _to_chapter3()
	_director().set_flag("ch3_debrief_done")
	await runner.get_tree().process_frame
	await _use_clock()
	check("eleven minutes behind" in _body(), "the phone is behind: " + _body())
	await _choose("Write both times down for Hale")
	_close()
	check(_director().has_flag("ch3_time_logged"), "logged")
	check_eq(str(_director().get_staff_line("staff_hale").get("text", "")),
			"Got your time note. It's filed with the inspection, not with any theory.", "Hale has the note")
	await _use_clock()
	check("already know" in _body(), "the moment is over: " + _body())
	_close()


func _closes_without_hale(label: String, flag: String) -> void:
	await _to_chapter3()
	_director().set_flag("ch3_debrief_done")
	await runner.get_tree().process_frame
	await _use_clock()
	await _choose(label)
	_close()
	check(_director().has_flag(flag), flag)
	check(not _director().has_flag("ch3_time_logged"), "not logged for Hale")
	check(not _director().has_open_interaction(CLOCK), "closed")
	check(str(_director().get_staff_line("staff_hale").get("text", "")).find("time note") == -1, "no Hale line")


func test_checking_the_ehr_closes_it() -> void:
	await _closes_without_hale("Check it against the EHR log", "ch3_time_checked")


func test_resetting_the_phone_closes_it() -> void:
	await _closes_without_hale("Reset the phone", "ch3_time_reset")


func test_hale_remembers_in_chapter_four_once_approved() -> void:
	var line: Dictionary = {}
	for entry: Dictionary in Acknowledgements.lines():
		if entry["id"] == "ack_ch3_time_logged":
			line = entry
	check(not line.is_empty(), "the acknowledgement exists")
	check(not bool(line.get("approved", true)), "gated until Bi approves")
	var approved: Dictionary = line.duplicate(true)
	approved["approved"] = true
	Acknowledgements.override([approved])
	await _to_chapter3()
	_director().set_flag("ch3_time_logged")
	check(_director().start_chapter("ch4"), "chapter 4")
	check_eq(str(Acknowledgements.pending(_director(), "staff_hale").get("id", "")), "ack_ch3_time_logged", "Hale remembers")


func test_data_stays_valid() -> void:
	check_eq(Acknowledgements.validate(), [] as Array[String], "acknowledgements valid")
