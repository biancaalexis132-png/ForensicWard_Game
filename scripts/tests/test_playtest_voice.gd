extends TestCase
## Owner playtest fixes: the protagonist's female/male choice (saved with the
## profile, picks the psychiatrist's voice with a male fallback) and Naomi
## Bennett's Chapter 1 opening, which must not say the same thing twice.

const MAIN_SCENE: String = "res://scenes/main/Main.tscn"
const PLAYER_LINE: String = "ch1_b2_player_001"
const BENNETT_GREETING: String = "ch1_b2_bennett_001"
const HANDOVER_SCENE: String = "ch1_b2_bennett_handover"

var _main: Node3D = null
var _subtitles: Array[String] = []


func after_each() -> void:
	AudioDirector.stop_dialogue()
	if EventBus.subtitle_shown.is_connected(_on_subtitle):
		EventBus.subtitle_shown.disconnect(_on_subtitle)
	if is_instance_valid(_main):
		_main.free()
	super.after_each()


func _on_subtitle(line_id: String, _speaker: String, _text: String, _duration: float) -> void:
	_subtitles.append(line_id)


func _choose_gender(gender: String) -> bool:
	var draft: Dictionary = ProtagonistProfile.get_profile()
	draft["gender"] = gender
	return ProtagonistProfile.apply_draft(draft)


# --- Gender choice ------------------------------------------------------------------

func test_profile_gender_round_trips_save_and_load() -> void:
	check_eq(ProtagonistProfile.gender(), "male", "a new game keeps the existing default voice")
	check(_choose_gender("female"), "female is a valid choice")
	check_eq(ProtagonistProfile.get_profile()["pronouns"], "", "free-text pronouns stay a separate field")
	check_eq(SaveManager.save_game(TEST_SAVE_SLOT), OK, "save")
	SaveManager.reset_all()
	check_eq(ProtagonistProfile.gender(), "male", "reset restores the default")
	check_eq(SaveManager.load_game(TEST_SAVE_SLOT), OK, "load")
	check_eq(ProtagonistProfile.gender(), "female", "the choice survives save and load")
	check(_choose_gender("male"), "male is a valid choice")
	check_eq(ProtagonistProfile.gender(), "male", "the choice can be changed back")
	check(not _choose_gender("robot"), "a value outside the catalog is rejected")
	check_eq(ProtagonistProfile.gender(), "male", "a rejected draft changes nothing")


func test_saves_from_before_the_choice_still_load() -> void:
	var legacy: Dictionary = ProtagonistProfile.default_data()
	legacy.erase("gender")
	legacy["name"] = "Dr Legacy"
	legacy["configured"] = true
	check(ProtagonistProfile.validate_save_data(legacy), "a profile without gender is still valid")
	ProtagonistProfile.load_save_data(legacy)
	check_eq(ProtagonistProfile.get_profile()["name"], "Dr Legacy", "the old profile loads")
	check_eq(ProtagonistProfile.gender(), "male", "an old profile keeps the original voice")
	var bad: Dictionary = ProtagonistProfile.default_data()
	bad["gender"] = 7
	check(not ProtagonistProfile.validate_save_data(bad), "a non-text gender is rejected")


func test_profile_screen_offers_the_choice() -> void:
	var panel: ProtagonistScreen = load("res://scenes/ui/ProtagonistScreen.tscn").instantiate()
	runner.add_child(panel)
	check_eq(panel.option_ids("gender"), ["female", "male"] as Array[String], "female and male psychiatrists are offered")
	check(panel._fields.get("pronouns") is LineEdit, "pronouns stay free text")
	panel.free()


func test_pronouns_pick_the_matching_voice_in_the_profile_screen() -> void:
	var panel: ProtagonistScreen = load("res://scenes/ui/ProtagonistScreen.tscn").instantiate()
	runner.add_child(panel)
	panel.open()
	var pronouns: LineEdit = panel._fields["pronouns"]
	pronouns.text_changed.emit("she/her")
	check_eq(panel.selected("gender"), "female", "she/her selects the female psychiatrist and voice")
	panel.confirm()
	check_eq(ProtagonistProfile.gender(), "female", "and confirming applies it")
	check_eq(AudioDirector.get_voice_variant("player"), "female", "so the psychiatrist speaks with the female voice")
	panel.open()
	pronouns.text_changed.emit("He/Him")
	check_eq(panel.selected("gender"), "male", "he/him selects the male voice")
	pronouns.text_changed.emit("they/them")
	check_eq(panel.selected("gender"), "male", "other pronouns leave the voice choice as it is")
	panel.close()
	panel.free()


func test_female_choice_selects_female_clip_with_male_fallback() -> void:
	var male_path: String = "res://audio/voice/ch1/%s.ogg" % PLAYER_LINE
	var female_path: String = "res://audio/voice/ch1/female/%s.ogg" % PLAYER_LINE
	check_eq(AudioDirector.get_voice_path(PLAYER_LINE), male_path, "default profile plays the male clip")
	check(_choose_gender("female"), "choose female")
	check_eq(AudioDirector.get_voice_variant("player"), "female", "the profile change reaches AudioDirector")
	check_eq(AudioDirector.get_voice_path(PLAYER_LINE), female_path, "female profile plays the female clip")
	var stream: AudioStream = AudioDirector.get_voice_stream(PLAYER_LINE)
	check(stream != null and stream.resource_path == female_path, "the female clip loads")
	check_eq(AudioDirector.get_voice_path(BENNETT_GREETING), "res://audio/voice/ch1/%s.ogg" % BENNETT_GREETING,
			"other speakers keep their own voice")
	# A player line with no female clip yet (here: a Bennett line relabelled as
	# the player's) falls back to the male clip.
	var original_greeting: Dictionary = AudioDirector._lines[BENNETT_GREETING].duplicate(true)
	AudioDirector._lines[BENNETT_GREETING]["speaker"] = "player"
	check_eq(AudioDirector.get_voice_path(BENNETT_GREETING), "res://audio/voice/ch1/%s.ogg" % BENNETT_GREETING,
			"missing female clip falls back to the male clip")
	AudioDirector._lines[BENNETT_GREETING] = original_greeting
	check(_choose_gender("male"), "choose male")
	check_eq(AudioDirector.get_voice_path(PLAYER_LINE), male_path, "male profile plays the male clip again")
	check(_choose_gender("female"), "choose female again")
	SaveManager.reset_all()
	check_eq(AudioDirector.get_voice_variant("player"), "", "a new game returns to the default voice")


func test_every_player_line_has_a_female_clip() -> void:
	check(_choose_gender("female"), "choose female")
	var count: int = 0
	for line_id: String in AudioDirector._lines:
		if AudioDirector._lines[line_id]["speaker"] != "player":
			continue
		count += 1
		check("/female/" in AudioDirector.get_voice_path(line_id), "female clip exists: " + line_id)
	check(count > 0, "player lines found")


# --- Naomi's opening ----------------------------------------------------------------

## Word triples shared between two texts, ignoring case and punctuation.
static func _shared_phrases(a: String, b: String) -> Array[String]:
	var shared: Array[String] = []
	var theirs: Dictionary = {}
	for phrase: String in _phrases(b):
		theirs[phrase] = true
	for phrase: String in _phrases(a):
		if theirs.has(phrase) and not phrase in shared:
			shared.append(phrase)
	return shared


static func _phrases(text: String) -> Array[String]:
	var clean: String = ""
	for character: String in text.to_lower():
		clean += character if character.is_valid_identifier() or character == "'" or character.is_valid_int() else " "
	var words: PackedStringArray = clean.split(" ", false)
	var result: Array[String] = []
	for index: int in maxi(0, words.size() - 2):
		result.append("%s %s %s" % [words[index], words[index + 1], words[index + 2]])
	return result


func test_naomi_opening_does_not_repeat_itself() -> void:
	var intro: String = ContentRegistry.get_staff("staff_bennett")["intro_line"]
	for line_id: String in AudioDirector.get_scene_lines(HANDOVER_SCENE):
		var line: Dictionary = AudioDirector.get_line(line_id)
		check_eq(_shared_phrases(intro, line["text"]), [] as Array[String],
				"her first panel and the handover do not repeat each other: " + line_id)
	check(AudioDirector.get_voice_stream(BENNETT_GREETING) != null, "the handover greeting clip loads")
	var intro_id: String = AudioDirector.find_line("staff_bennett", intro)
	check(AudioDirector.get_voice_stream(intro_id) != null, "the shortened intro is voiced")


func test_talking_to_naomi_again_does_not_replay_her_line() -> void:
	_main = load(MAIN_SCENE).instantiate()
	runner.add_child(_main)
	EventBus.subtitle_shown.connect(_on_subtitle)
	var bennett: WardCharacter = (_main.get_node("World") as AuthoredWorld).get_character("staff_bennett")
	var info: InfoPanel = _main.get_node("InfoPanel")
	var intro_id: String = AudioDirector.find_line("staff_bennett", ContentRegistry.get_staff("staff_bennett")["intro_line"])
	var director: ChapterDirector = _main.get_tree().get_first_node_in_group(ChapterDirector.GROUP)
	check(director.first_talk_plays_scene("staff_bennett"), "her first talk starts the voiced handover")
	(bennett.get_node("Interactable") as Interactable).interact(_main.get_node("Player"))
	await _frames(3)
	check(info.is_open, "first talk: her panel opens with the intro text")
	# Mac playtest 2026-11-05: the voiced intro came before her greeting. The
	# handover speaks first; the intro is read on the panel.
	check(not intro_id in _subtitles, "first talk: the intro is not voiced ahead of the handover")
	await runner.get_tree().create_timer(0.6).timeout
	check(not _subtitles.is_empty() and _subtitles[0] == BENNETT_GREETING,
			"first talk: her greeting is the first line heard (%s)" % str(_subtitles))
	check(not director.first_talk_plays_scene("staff_bennett"), "only the first talk")
	info.close()
	AudioDirector.cancel_pending_events()
	await runner.get_tree().create_timer(0.2).timeout
	_subtitles.clear()
	(bennett.get_node("Interactable") as Interactable).interact(_main.get_node("Player"))
	await _frames(3)
	check(info.is_open, "second talk: her panel still opens")
	check(not info.is_speaking(), "second talk: the heard line is not replayed")
	check(not intro_id in _subtitles, "second talk: no repeated subtitle")
	check_eq(_subtitles.filter(func(id: String) -> bool: return id in AudioDirector.get_scene_lines(HANDOVER_SCENE)),
			[] as Array[String], "the handover scene plays only once")
	info.close()


func _frames(count: int) -> void:
	for _i: int in count:
		await runner.get_tree().process_frame


func test_handover_camera_tracks_live_lines_and_returns_control() -> void:
	var reduced: bool = Settings.get_value("reduce_motion")
	Settings.set_value("reduce_motion", false)
	_main = load(MAIN_SCENE).instantiate()
	runner.add_child(_main)
	var actor: WardCharacter = (_main.get_node("World") as AuthoredWorld).get_character("staff_bennett")
	var info: InfoPanel = _main.get_node("InfoPanel")
	var card: Control = info.get_node("Root/Panel")
	var left: float = card.anchor_left
	var view: Viewport = info.get_viewport()
	var original: Camera3D = view.get_camera_3d()
	var player: Node3D = _main.get_node("Player")
	player.global_position = actor.global_position + Vector3.BACK * 1.6
	var start: Transform3D = original.global_transform
	(actor.get_node("Interactable") as Interactable).interact(player)
	await runner.get_tree().create_timer(0.6).timeout
	var lens: Camera3D = view.get_camera_3d()
	check(lens != original, "first greeting frames the live actor")
	check(card.anchor_left > 0.5, "card clears the performance")
	var face: Vector2 = lens.unproject_position(actor.global_position + Vector3.UP * 1.55)
	check(face.x > 0 and face.x < card.position.x and face.y > 0, "face visible beside card")
	info.close()
	check_eq(view.get_camera_3d(), original, "close immediately restores first person")
	check_eq(card.anchor_left, left, "card layout restored")
	check_eq(original.global_transform, start, "original camera did not move")
	AudioDirector.cancel_pending_events()
	var badge: Dictionary = {"voice_speaker": "staff_bennett", "voiced": false}
	info.open(badge)
	for id: String in AudioDirector.get_scene_lines(HANDOVER_SCENE):
		EventBus.subtitle_shown.emit(id, "", "", 1.0)
		check(view.get_camera_3d() != original, "framed " + id)
		EventBus.dialogue_line_finished.emit(id, true)
	check_eq(view.get_camera_3d(), original, "last line restores first person")
	info.open(badge)
	EventBus.subtitle_shown.emit(BENNETT_GREETING, "", "", 1.0)
	EventBus.dialogue_line_finished.emit(BENNETT_GREETING, false)
	check_eq(view.get_camera_3d(), original, "interruption releases the camera")
	Settings.set_value("reduce_motion", true)
	info.open(badge)
	EventBus.subtitle_shown.emit(BENNETT_GREETING, "", "", 1.0)
	check_eq(view.get_camera_3d(), original, "reduce motion keeps first person")
	info.close()
	Settings.set_value("reduce_motion", reduced)


func test_system_speech_cast_and_caption_boundaries() -> void:
	var voices: Array = [
		{"name": "Samantha", "language": "en_US", "id": "a"},
		{"name": "Daniel", "language": "en-GB", "id": "b"},
		{"name": "Rishi", "language": "en_IN", "id": "c"},
		{"name": "Reed", "language": "es_ES", "id": "d"}]
	check_eq(AudioDirector.system_voice_id(voices, "player", true), "a", "female profile")
	check_eq(AudioDirector.system_voice_id(voices, "player", false), "b", "male profile")
	check_eq(AudioDirector.system_voice_id(voices, "staff_sitter_adler", false), "c", "distinct sitter")
	check_eq(AudioDirector.system_voice_id([], "player", false), "", "no installed voices")
	check_eq(AudioDirector.system_voice_id(voices, "narrator", false), "", "no stage directions")
	check_eq(AudioDirector.system_voice_id([voices[3]], "pt_elias_ward", false), "", "English only")
	check_eq(WardRoundScreen.reply_words("Test: “Hello.”", "Test"), "Hello.", "only quoted speech")
	check_eq(WardRoundScreen.reply_words("(Looks away.)", "Test"), "", "nonverbal")
	check_eq(WardRoundScreen.reply_words("(Nods.) Hello.", "Test"), "Hello.", "strip acting direction")
	check_eq(WardRoundScreen.reply_words("Test looks away.", "Test"), "", "observations stay silent")
	check_eq(WardRoundScreen.reply_words("Other: “Hello.”", "Test"), "", "wrong speaker")


func test_stale_speech_callback_cannot_cut_off_next_line() -> void:
	AudioDirector.play_text("You", "Hello.", "player")
	AudioDirector.stop_dialogue()
	AudioDirector.play_text("Tom", "Hello.", "staff_sitter_adler")
	AudioDirector._speech_ended(-1)
	check(AudioDirector.is_dialogue_playing(), "stale callback ignored")
	AudioDirector.stop_dialogue()
	check(not AudioDirector.is_dialogue_playing(), "skip or close releases voice")


func test_replay_keeps_the_encounter_transcript_unchanged() -> void:
	_main = load(MAIN_SCENE).instantiate()
	runner.add_child(_main)
	await wait_physics_frames(2)
	EventBus.ui_panel_requested.emit("interview", {"patient_id": "pt_elias_ward"})
	var screen: EncounterScreen = _main.get_node("EncounterScreen")
	check(screen.do_step("open_introduce"), "start the introduction")
	for i: int in 30:
		if not screen.is_presenting():
			break
		screen.skip_line()
		await wait_physics_frames(4)
	var before: String = screen.get_transcript_text()
	check("Tom" in before, "sitter has replied")
	check_eq(screen._last_exchange.size(), 2, "doctor, then sitter, no stage directions")
	screen.repeat_exchange()
	check(screen.is_presenting(), "replay started")
	screen.skip_all()
	check_eq(screen.get_transcript_text(), before, "replay did not add another step")
	screen.close()
	check(not AudioDirector.is_voice_busy(), "leaving releases the voice channel")


func test_interview_portraits_preserve_exam_and_restore_camera() -> void:
	_main = load(MAIN_SCENE).instantiate()
	runner.add_child(_main)
	await wait_physics_frames(2)
	var view: Viewport = runner.get_viewport()
	var previous: Camera3D = view.get_camera_3d()
	var reduced: bool = Settings.get_value("reduce_motion")
	Settings.set_value("reduce_motion", false)
	EventBus.ui_panel_requested.emit("interview", {"patient_id": "pt_elias_ward"})
	var screen: EncounterScreen = _main.get_node("EncounterScreen")
	var stage: EncounterStage = screen._stage
	await wait_physics_frames(5)
	var wide: Camera3D = view.get_camera_3d()
	var roles: Dictionary = {"player": "doctor", "staff_sitter_adler": "sitter", "pt_elias_ward": "patient"}
	for speaker: String in roles:
		stage.frame_voice(speaker)
		check(view.get_camera_3d() == stage.portrait, speaker + " gets a portrait")
		var head: Vector3 = stage._markers[roles[speaker] + "_head"].global_position
		var at: Vector2 = stage.portrait.unproject_position(head) / view.get_visible_rect().size
		check(at.x > 0.25 and at.x < 0.75 and at.y > 0.12 and at.y < 0.4, "clear of transcript: %s %s" % [speaker, at])
	stage.settle()
	check(view.get_camera_3d() == wide, "wide after speaking")
	Settings.set_value("reduce_motion", true)
	stage.beat("staff_sitter_adler", "read_clipboard")
	stage.frame_voice("staff_sitter_adler")
	check(view.get_camera_3d() == wide, "no reverse cut with reduced motion")
	Settings.set_value("reduce_motion", false)
	stage.perform("exam_pulse")
	stage.frame_voice("player")
	check(view.get_camera_3d() != stage.portrait, "exam takes priority")
	screen.close()
	check(view.get_camera_3d() == previous, "first person restored")
	Settings.set_value("reduce_motion", reduced)
