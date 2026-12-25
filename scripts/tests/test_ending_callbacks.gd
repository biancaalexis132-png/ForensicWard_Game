extends TestCase
## The last chapter remembers the first choices: Naomi tells you how the
## Chapter 1 phone call turned out, and Voss mentions the Chapter 3 time note.
## Lines are gated until Bi approves them.

const MAIN_SCENE: String = "res://scenes/main/Main.tscn"
const IDS: Array[String] = ["ack_ch1_phone_visit_ch5", "ack_ch1_phone_late_ch5", "ack_ch3_time_logged_ch5"]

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


func _lines() -> Array:
	return Acknowledgements.lines().filter(func(line: Dictionary) -> bool: return str(line["id"]) in IDS)


func _approved_copies() -> Array:
	var copies: Array = []
	for line: Dictionary in _lines():
		var copy: Dictionary = line.duplicate(true)
		copy["approved"] = true
		copies.append(copy)
	return copies


func _play_to_chapter5(flags: Dictionary) -> void:
	for chapter: String in ["ch1", "ch2", "ch3", "ch4", "ch5"]:
		if chapter != "ch1":
			check(_director().start_chapter(chapter), chapter)
		for flag: String in flags.get(chapter, []):
			_director().set_flag(flag)
	await runner.get_tree().process_frame


func test_data_is_valid_and_gated() -> void:
	check_eq(Acknowledgements.validate(), [] as Array[String], "acknowledgements valid")
	check_eq(_lines().size(), 3, "three callbacks")
	for line: Dictionary in _lines():
		check(not bool(line.get("approved", true)), "gated until Bi approves: " + str(line["id"]))
		check_eq(str(line["chapter"]), "ch5", "plays in the last chapter")


func test_naomi_remembers_the_message() -> void:
	Acknowledgements.override(_approved_copies())
	await _play_to_chapter5({"ch1": ["ch1_phone_message_taken"]})
	check_eq(str(Acknowledgements.pending(_director(), "staff_bennett").get("id", "")), "ack_ch1_phone_visit_ch5", "the visit")


func test_naomi_remembers_the_call_back() -> void:
	Acknowledgements.override(_approved_copies())
	await _play_to_chapter5({"ch1": ["ch1_phone_call_back"]})
	check_eq(str(Acknowledgements.pending(_director(), "staff_bennett").get("id", "")), "ack_ch1_phone_late_ch5", "the late call")


func test_voss_remembers_the_time_note_only_if_logged() -> void:
	Acknowledgements.override(_approved_copies())
	await _play_to_chapter5({"ch3": ["ch3_time_reset"]})
	check(Acknowledgements.pending(_director(), "staff_voss").is_empty(), "nothing to remember after a reset")
	_main.free()
	_main = load(MAIN_SCENE).instantiate()
	runner.add_child(_main)
	SaveManager.reset_all()
	await runner.get_tree().process_frame
	await _play_to_chapter5({"ch3": ["ch3_time_logged"]})
	check_eq(str(Acknowledgements.pending(_director(), "staff_voss").get("id", "")), "ack_ch3_time_logged_ch5", "the time note")
