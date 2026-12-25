extends TestCase
## Chapter story scenes: cutscenes with trigger "story_beat" queue when their
## beat fires and play once the screen, zone transitions and dialogue are clear.

const MAIN_SCENE: String = "res://scenes/main/Main.tscn"
const SCENES: Dictionary = {
	"cs_ch01_scene_handover": "beat_b2_handover",
	"cs_ch01_scene_records": "beat_b5_records",
	"cs_ch01_scene_night": "beat_b6_intercom",
	"cs_ch02_scene_mara": "beat_ch2_mara_referred",
	"cs_ch02_scene_lobby": "beat_ch2_lobby_ajar",
	"cs_ch02_scene_hours": "beat_ch2_hours_unaccounted",
	"cs_ch03_scene_threshold": "beat_ch3_open_threshold",
	"cs_ch03_scene_route": "beat_ch3_route_repeat",
	"cs_ch04_scene_paper": "beat_ch4_personal_call",
	"cs_ch04_scene_brief": "beat_ch4_loop_briefed",
	"cs_ch04_scene_repeat": "beat_ch4_repetition_observed",
	"cs_ch05_scene_room": "beat_ch5_room_two_states",
	"cs_ch05_scene_care": "beat_ch5_care_called",
}

var _main: Node3D = null


func before_each() -> void:
	super.before_each()
	_main = load(MAIN_SCENE).instantiate()
	runner.add_child(_main)
	_scenes().set_process(false)


func after_each() -> void:
	runner.get_tree().paused = false
	AudioDirector.stop_dialogue()
	AudioDirector.stop_music(0.01)
	AudioDirector.cancel_pending_events()
	if is_instance_valid(_main):
		_main.free()
	super.after_each()


func _scenes() -> StoryScenes:
	return _main.get_node("StoryScenes") as StoryScenes


func _cutscene() -> CutsceneDirector:
	return _main.get_node("CutsceneDirector") as CutsceneDirector


func test_scenes_are_valid_narrated_and_follow_real_beats() -> void:
	for id: String in SCENES:
		var errors: Array[String] = []
		var data: Dictionary = CutsceneRegistry.get_cutscene(id, errors)
		check_eq(errors, [] as Array[String], id + " validates")
		var chapter: String = str(data.get("chapter_id", ""))
		var beats: Array = (ContentRegistry.get_story(chapter).get("beats", []) as Array).map(func(b: Dictionary) -> String: return str(b["id"]))
		check_eq(CutsceneRegistry.story_beat_cutscene(chapter, SCENES[id]), id, id + " is found for its beat")
		check(SCENES[id] in beats, id + " follows a beat that exists")
		for panel: Dictionary in data["panels"]:
			check_eq((panel["layers"] as Array).size(), 1, id + " paints nothing over the owner's art")
			var text: String = str(AudioDirector.get_line(str(panel["line_id"])).get("text", ""))
			check(not text.is_empty(), id + " is subtitled: " + str(panel["line_id"]))
			check(AudioDirector.get_voice_stream(str(panel["line_id"])) != null, id + " is voiced: " + str(panel["line_id"]))
	check_eq(CutsceneRegistry.story_beat_cutscene("ch2", "beat_b6_intercom"), "", "a scene belongs to its own chapter")


func test_story_beat_needs_its_beat_id() -> void:
	var data: Dictionary = CutsceneRegistry.get_cutscene("cs_ch01_scene_night").duplicate(true)
	data["trigger"] = {"kind": "story_beat"}
	check_contains(CutsceneRegistry.validate(data, CutsceneRegistry.reference_context()), "needs the beat_id",
			"a story scene names the beat it follows")


func test_scene_waits_for_open_screens_then_plays_once() -> void:
	var scenes: StoryScenes = _scenes()
	EventBus.ui_panel_requested.emit(InfoPanel.PANEL_ID, {"title": "Test", "body": "A conversation is open."})
	EventBus.story_beat_fired.emit("beat_b6_intercom")
	EventBus.story_beat_fired.emit("beat_b6_intercom")
	check_eq(scenes.get_pending(), ["cs_ch01_scene_night"] as Array[String], "queued once")
	check_eq(scenes.advance(10.0), "", "nothing plays over an open screen")
	(_main.get_node("InfoPanel") as InfoPanel).close()
	check_eq(scenes.advance(0.5), "", "a short pause once the screen clears")
	check_eq(scenes.advance(StoryScenes.SETTLE_SECONDS), "cs_ch01_scene_night", "then the scene plays")
	check(_cutscene().is_open, "the scene is on screen")
	check_eq((_main as Main).get_presentation_state(), Main.STORY_SCENE, "its own presentation state")
	check(not (_main.get_node("Player") as FirstPersonController).input_enabled, "the scene owns input")
	var before: Dictionary = SaveManager.capture_state()
	_cutscene().skip()
	check_eq((_main as Main).get_presentation_state(), Main.GAMEPLAY, "back to gameplay")
	check((_main.get_node("Player") as FirstPersonController).input_enabled, "player input restored")
	check_eq(SaveManager.capture_state(), before, "the scene writes no game state")
	check(scenes.get_pending().is_empty(), "played once")


func test_scene_waits_for_dialogue_to_finish() -> void:
	var scenes: StoryScenes = _scenes()
	EventBus.story_beat_fired.emit("beat_b2_handover")
	AudioDirector.play_line("ch1_b2_bennett_001")
	check(AudioDirector.is_dialogue_playing(), "Naomi is speaking")
	check_eq(scenes.advance(10.0), "", "never over a voiced line")
	AudioDirector.stop_dialogue()
	check_eq(scenes.advance(StoryScenes.SETTLE_SECONDS + 0.1), "cs_ch01_scene_handover", "plays once she has finished")
	_cutscene().skip()


func test_a_queued_scene_survives_save_and_load() -> void:
	var scenes: StoryScenes = _scenes()
	EventBus.ui_panel_requested.emit(InfoPanel.PANEL_ID, {"title": "Test", "body": "Still busy."})
	EventBus.story_beat_fired.emit("beat_b5_records")
	var saved: Dictionary = scenes.to_save_data()
	check_eq(saved, {"pending": ["cs_ch01_scene_records"]}, "the queue is saved")
	scenes.reset_state()
	check(scenes.get_pending().is_empty(), "a new game starts with nothing queued")
	check(scenes.validate_save_data(saved), "the saved queue validates")
	scenes.load_save_data(saved)
	check_eq(scenes.get_pending(), ["cs_ch01_scene_records"] as Array[String], "loading restores it")
	scenes.load_save_data({"pending": ["cs_not_a_scene", 4]})
	check(scenes.get_pending().is_empty(), "unknown entries are dropped")
	(_main.get_node("InfoPanel") as InfoPanel).close()
