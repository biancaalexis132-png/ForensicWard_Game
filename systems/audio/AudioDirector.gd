extends Node
## AudioDirector — adaptive audio engine (Autoload singleton, registered as "AudioDirector").
##
## Owns every long-lived audio player and the bus layout. Content lives in data:
##   res://audio/cues.json         cues (streams + bus + flags), locations, events
##   res://data/narrative/*.json   dialogue lines; clips at audio/voice/<chapter>/<line_id>.ogg
##   res://audio/music_ai/music_cues.json  optional: AI-generated score (cues + music
##                                 states), kept separate from procedural assets
##
## Features: location ambience with day/night variants and crossfades, room
## reverb per location, music states whose calm/intense variants crossfade with
## an intensity control, music contexts (main menu, cinematic, emotional scene,
## credits) that take over the music and hand it back, repeat handling for
## through-composed tracks, one-shot and 3D positional SFX, dialogue playback
## that drives subtitles and ducks music and ambience, per-bus volume settings
## and a "reduce startling audio" accessibility option.
##
## Listens to EventBus.shift_started (day/night) and EventBus.narrative_event_fired
## (authored audio events). It deliberately does NOT listen to objectivity or
## bleed-stage changes: anomaly audio is started only by explicit narrative events,
## so it never implies the player character is ill.
##
## Usage:
##     AudioDirector.set_location("corridor")
##     EventBus.narrative_event_fired.emit("ch1_pager_bennett", {})
##     await AudioDirector.play_scene("ch1_b2_bennett_handover")

const CUES_PATH: String = "res://audio/cues.json"
const AI_MUSIC_CUES_PATH: String = "res://audio/music_ai/music_cues.json"
const NARRATIVE_DIR: String = "res://data/narrative"
const VOICE_DIR: String = "res://audio/voice"
## Alternative voices a speaker can use: speaker -> variant names. A variant clip
## lives at audio/voice/<chapter>/<variant>/<line_id>.ogg. Keep in step with
## VOICE_VARIANTS in tools/audio/generate_voice.py.
const VOICE_VARIANTS: Dictionary = {"player": ["female"]}
const SETTINGS_PATH: String = "user://audio_settings.cfg"
const SETTINGS_SECTION: String = "audio"

const SILENT_DB: float = -80.0
const LOWPASS_OPEN_HZ: float = 20000.0
## Music intensity 0..1 opens the Music bus low-pass from this cutoff to fully open.
const MUSIC_DARK_HZ: float = 900.0
## "Reduce startling audio": startle-flagged cues play this much quieter and fade in.
const STARTLE_REDUCTION_DB: float = -10.0
const STARTLE_FADE_IN: float = 0.6
const LINE_GAP_SECONDS: float = 0.35
## Ducking while anyone speaks, so music and ambience never mask dialogue.
const DIALOGUE_DUCK_MUSIC_DB: float = -9.0
const DIALOGUE_DUCK_AMBIENCE_DB: float = -4.0
const DIALOGUE_DUCK_ATTACK: float = 0.3
const DIALOGUE_DUCK_RELEASE: float = 1.2
## Crossfade time when intensity moves a music state to another variant.
const MUSIC_VARIANT_FADE: float = 4.0
## Fade-in when a "repeat_after" cue starts again after its rest.
const MUSIC_REPEAT_FADE: float = 6.0
## Default crossfade into and out of a music context.
const MUSIC_CONTEXT_FADE: float = 3.0

## Player-facing settings. Volumes are linear 0..1.
const SETTING_DEFAULTS: Dictionary = {
	"volume_master": 1.0,
	"volume_music": 1.0,
	"volume_ambient": 1.0,
	"volume_sfx": 1.0,
	"volume_voice": 1.0,
	"reduce_startling_audio": false,
	"music_intensity_cap": 1.0,
	## Quiet music under the ward ambience during play (music states marked
	## "underscore"), relative to its authored level. 0 turns it off.
	"volume_play_music": 0.6,
}
const VOLUME_BUSES: Dictionary = {
	"volume_master": "Master", "volume_music": "Music", "volume_ambient": "Ambient",
	"volume_sfx": "SFX", "volume_voice": "Voice",
}

## Emitted internally when a dialogue line ends. `completed` is false if it was stopped.
signal _line_done(line_id: String, completed: bool)

## Tests set this to false so they never overwrite the player's settings file.
var persist: bool = true

var _settings: Dictionary = {}
var _cues: Dictionary = {}
var _locations: Dictionary = {}
var _events: Dictionary = {}
var _music_states: Dictionary = {} ## state_id -> [{cue, min_intensity}] sorted ascending
var _music_contexts: Dictionary = {} ## context_id -> {cue, ambience: keep|duck|stop, ambience_db, fade}
var _context_stack: Array[String] = [] ## Active contexts, newest last.
var _lines: Dictionary = {}  ## line_id -> {id, chapter, speaker, speaker_name, text}
var _text_index: Dictionary = {} ## "speaker\u001ftext" -> line_id (first authored wins)
var _choice_index: Dictionary = {} ## "patient_id:choice_id" -> spoken question line_id
## Conversations in progress (ConversationPlayer, narrative scenes). A narrative
## event's scene waits for them, so two voices never talk over each other.
var _conversations: int = 0
var _text_serial: int = 0
## Bumped by cancel_pending_events(); trigger_event actions from an older value are dropped.
var _event_generation: int = 0
var _scenes: Dictionary = {} ## scene_id -> Array of line ids

var _location: String = ""
var _shift: String = "day"
var _music_intensity: float = 1.0
var _music_state: String = ""
## True while the music state came from the location, so leaving for a
## location without one fades it out (explicitly started music is left alone).
var _music_from_location: bool = false
var _music_cue: String = "" ## Cue on the active music slot.
var _music_token: int = 0 ## Bumped on every music change; stale repeats compare it.
var _music_cycle_done: bool = false ## The current play-through has begun its repeat or tail fade.
var _dialogue_ducked: bool = false
var _context_ambience_db: float = 0.0 ## Ambience duck held by the active music context.
var _ambience_players: Array[AudioStreamPlayer] = []
var _detail_players: Array[AudioStreamPlayer] = [] ## Optional second ambience layer.
var _music_players: Array[AudioStreamPlayer] = []
var _slots: Dictionary = {"ambience": 0, "detail": 0, "music": 0} ## Active slot per two-slot layer.
var _randomizers: Dictionary = {} ## cue_id -> AudioStreamRandomizer for multi-take cues.
var _tweens: Dictionary = {} ## Object -> Tween, so a new fade replaces the old one.
var _current_line_id: String = ""
var _current_line_token: int = 0
var _current_voice: Node = null
var _speech_token: int = 0
## speaker -> the VOICE_VARIANTS entry it uses now; absent = main voice.
var _voice_variants: Dictionary = {}
## Bumped whenever dialogue is started or stopped, so a scene notices interruptions.
var _dialogue_token: int = 0
## Recap narration shares speech ducking but never enters gameplay dialogue.
var _narration_voice: AudioStreamPlayer
var _narration_id: String = ""
var _narration_paused: bool = false
var _narration_finished: bool = true
var _narration_length: float = 0.0

var _ambience_lowpass: AudioEffectLowPassFilter
var _music_lowpass: AudioEffectLowPassFilter
var _sfx_reverb: AudioEffectReverb
var _music_duck: AudioEffectAmplify
var _ambience_duck: AudioEffectAmplify
var _voice_reverb: AudioEffectReverb


func _ready() -> void:
	_setup_buses()
	_load_cues()
	_load_narrative()
	for slot: int in 2:
		_ambience_players.append(_new_player("AmbienceBed", "Ambience%d" % slot))
		_detail_players.append(_new_player("AmbienceBed", "AmbienceDetail%d" % slot))
		_music_players.append(_new_player("Music", "Music%d" % slot))
	_load_settings()
	_shift = GameState.shift
	EventBus.shift_started.connect(_on_shift_started)
	EventBus.narrative_event_fired.connect(_on_narrative_event_fired)
	EventBus.game_loaded.connect(func(_slot: int) -> void: cancel_pending_events())
	EventBus.protagonist_profile_changed.connect(_on_protagonist_profile_changed)


func _process(_delta: float) -> void:
	_update_music_cycle()


# ===========================================================================
# Settings
# ===========================================================================

func get_setting(key: String) -> Variant:
	return _settings.get(key, SETTING_DEFAULTS.get(key))


func set_setting(key: String, value: Variant) -> void:
	if not SETTING_DEFAULTS.has(key):
		push_error("AudioDirector: unknown setting '%s'" % key)
		return
	if typeof(SETTING_DEFAULTS[key]) == TYPE_FLOAT and (value is int or value is float):
		value = clampf(float(value), 0.0, 1.0)
	elif typeof(value) != typeof(SETTING_DEFAULTS[key]):
		push_error("AudioDirector: '%s' expects %s" % [key, type_string(typeof(SETTING_DEFAULTS[key]))])
		return
	_settings[key] = value
	_apply_setting(key)
	if persist:
		_save_settings()


func _apply_setting(key: String) -> void:
	if VOLUME_BUSES.has(key):
		var bus: int = AudioServer.get_bus_index(VOLUME_BUSES[key])
		var volume: float = _settings[key]
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume, 0.0001)))
		AudioServer.set_bus_mute(bus, volume <= 0.0)
	elif key == "music_intensity_cap":
		set_music_intensity(_music_intensity)
	elif key == "volume_play_music" and _current_variant().get("underscore", false):
		_crossfade(_music_players, "music", _variant_for_intensity(), _variant_db(), 1.0)


func _load_settings() -> void:
	_settings = SETTING_DEFAULTS.duplicate()
	var config: ConfigFile = ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		for key: String in SETTING_DEFAULTS:
			var stored: Variant = config.get_value(SETTINGS_SECTION, key, SETTING_DEFAULTS[key])
			if typeof(stored) == typeof(SETTING_DEFAULTS[key]):
				_settings[key] = stored
	for key: String in _settings:
		_apply_setting(key)


func _save_settings() -> void:
	var config: ConfigFile = ConfigFile.new()
	for key: String in _settings:
		config.set_value(SETTINGS_SECTION, key, _settings[key])
	var error: Error = config.save(SETTINGS_PATH)
	if error != OK:
		push_error("AudioDirector: could not save %s (%s)" % [SETTINGS_PATH, error_string(error)])


# ===========================================================================
# Location ambience, day/night and room acoustics
# ===========================================================================

func get_location() -> String:
	return _location


## Switches to a location from audio/cues.json, crossfading its ambience bed.
func set_location(location_id: String, fade_seconds: float = 2.0) -> void:
	if not _locations.has(location_id):
		push_warning("AudioDirector: unknown location '%s'" % location_id)
		return
	_location = location_id
	_apply_location(fade_seconds)


## Fades out all ambience and forgets the location (e.g. menus, cutscenes in silence).
func stop_ambience(fade_seconds: float = 2.0) -> void:
	_location = ""
	_crossfade(_ambience_players, "ambience", "", 0.0, fade_seconds)
	_crossfade(_detail_players, "detail", "", 0.0, fade_seconds)


## The ambience player currently fading in or playing (for tests and debugging).
func get_active_ambience() -> AudioStreamPlayer:
	return _ambience_players[_slots["ambience"]]


## The detail-layer player (e.g. distant chatter over the base bed).
func get_active_ambience_detail() -> AudioStreamPlayer:
	return _detail_players[_slots["detail"]]


func _on_shift_started(_day: int, shift: String) -> void:
	_shift = shift
	if not _location.is_empty():
		_apply_location(4.0)


func _apply_location(fade_seconds: float) -> void:
	var location: Dictionary = _locations[_location]
	var layer: Dictionary = location.get(_shift, location.get("day", {}))
	var context: Dictionary = _music_contexts.get(get_music_context(), {})
	if context.get("ambience", "keep") != "stop":
		_crossfade(_ambience_players, "ambience", str(layer.get("ambience", "")), float(layer.get("volume_db", 0.0)), fade_seconds)
		_crossfade(_detail_players, "detail", str(layer.get("detail", "")), float(layer.get("detail_volume_db", 0.0)), fade_seconds)
	if context.is_empty(): # A music context keeps the music until it ends.
		_follow_location_music(str(layer.get("music_state", "")), maxf(fade_seconds, 3.0))
	var cutoff: float = float(layer.get("lowpass_hz", LOWPASS_OPEN_HZ))
	_tween(_ambience_lowpass, "cutoff_hz", cutoff, fade_seconds)
	var reverb: Dictionary = location.get("reverb", {})
	for effect: AudioEffectReverb in [_sfx_reverb, _voice_reverb]:
		effect.room_size = float(reverb.get("room_size", 0.3))
		effect.damping = float(reverb.get("damping", 0.6))
	_sfx_reverb.wet = float(reverb.get("wet", 0.0))
	_voice_reverb.wet = float(reverb.get("wet", 0.0)) * 0.5 # Keep dialogue intelligible.


## Enters the location's music state, or fades out music the previous
## location started when this one has none (e.g. leaving the corridor for
## Ward Zero, which relies on ambience and controlled silence).
func _follow_location_music(state_id: String, fade_seconds: float) -> void:
	if not state_id.is_empty():
		set_music_state(state_id, fade_seconds)
		_music_from_location = true
	elif _music_from_location:
		stop_music(fade_seconds)


# ===========================================================================
# Music
# ===========================================================================

## Crossfades to a looping or long music cue. An empty cue fades music out.
## Playing a cue directly leaves any music state.
func play_music(cue_id: String, fade_seconds: float = 3.0) -> void:
	_music_state = ""
	_music_from_location = false
	_crossfade(_music_players, "music", cue_id, 0.0, fade_seconds)


func stop_music(fade_seconds: float = 3.0) -> void:
	play_music("", fade_seconds)


## Enters a music state (e.g. "after_hours"): its variant for the current
## intensity crossfades in, and later intensity changes swap variants.
func set_music_state(state_id: String, fade_seconds: float = 4.0) -> void:
	if not _music_states.has(state_id):
		push_warning("AudioDirector: unknown music state '%s'" % state_id)
		return
	_music_state = state_id
	_music_from_location = false
	_crossfade(_music_players, "music", _variant_for_intensity(), _variant_db(), fade_seconds)


func get_music_state() -> String:
	return _music_state


## Starts a music context from audio/cues.json "music_contexts" (main_menu,
## cinematic, emotional, ending_credits). Its cue crossfades in and it may stop
## or duck the ambience bed. Contexts stack: the newest one plays, and ending
## it returns to the one below, or to the location's music when none is left.
## A context whose cue plays once ends by itself when the cue finishes.
func start_music_context(context_id: String) -> void:
	if not _music_contexts.has(context_id):
		push_warning("AudioDirector: unknown music context '%s'" % context_id)
		return
	_context_stack.erase(context_id)
	_context_stack.append(context_id)
	_apply_music_context(float(_music_contexts[context_id].get("fade", MUSIC_CONTEXT_FADE)))


## Ends a context (a no-op if it is not active). Fades over the context's own fade time.
func end_music_context(context_id: String) -> void:
	if not context_id in _context_stack:
		return
	var was_current: bool = get_music_context() == context_id
	_context_stack.erase(context_id)
	if was_current:
		_apply_music_context(float(_music_contexts[context_id].get("fade", MUSIC_CONTEXT_FADE)))


## Forgets every context without restoring anything (scene teardown, tests).
func clear_music_contexts() -> void:
	_context_stack.clear()
	_context_ambience_db = 0.0
	_update_ambience_duck(0.01)


## The music context currently playing, or "" when the location drives music.
func get_music_context() -> String:
	return _context_stack.back() if not _context_stack.is_empty() else ""


## Adds or replaces a context: {cue, ambience: "keep"|"duck"|"stop", ambience_db, fade}.
func register_music_context(context_id: String, context: Dictionary) -> void:
	_music_contexts[context_id] = context


func _apply_music_context(fade_seconds: float) -> void:
	var context_id: String = get_music_context()
	var context: Dictionary = _music_contexts.get(context_id, {})
	_context_ambience_db = float(context.get("ambience_db", -6.0)) if context.get("ambience") == "duck" else 0.0
	_update_ambience_duck(fade_seconds)
	if context.is_empty():
		# Back to the world: the location restores its ambience and music.
		_music_from_location = true
		if _location.is_empty():
			stop_music(fade_seconds)
		else:
			_apply_location(fade_seconds)
		return
	if context.get("ambience") == "stop":
		_crossfade(_ambience_players, "ambience", "", 0.0, fade_seconds)
		_crossfade(_detail_players, "detail", "", 0.0, fade_seconds)
	elif not _location.is_empty() and not get_active_ambience().playing:
		_apply_location(fade_seconds) # Coming back from a context that stopped ambience.
	var cue_id: String = str(context.get("cue", ""))
	play_music(cue_id, fade_seconds)
	var cue: Dictionary = _cues.get(cue_id, {})
	if not cue.is_empty() and not (cue.get("loop", false) or cue.has("loop_crossfade") or cue.has("repeat_after")):
		var player: AudioStreamPlayer = get_active_music()
		# A play-once context cut short leaves its one-shot hook on the player;
		# Godot treats the rebound callable as the same one and would refuse it.
		for connection: Dictionary in player.finished.get_connections():
			if connection["callable"].get_method() == &"_on_context_music_finished":
				player.finished.disconnect(connection["callable"])
		player.finished.connect(_on_context_music_finished.bind(context_id, _music_token), CONNECT_ONE_SHOT)


func _on_context_music_finished(context_id: String, token: int) -> void:
	if token == _music_token:
		end_music_context(context_id)


## Repeats through-composed tracks that are not native loops (see cues.json
## "_note"): "loop_crossfade" crossfades the tail into a fresh start;
## "tail_fade" fades the last seconds out and "repeat_after" rests in silence
## before playing again. Runs every frame; cheap when nothing is due.
func _update_music_cycle() -> void:
	if _music_cycle_done or _music_cue.is_empty():
		return
	var player: AudioStreamPlayer = get_active_music()
	if not player.playing or player.stream == null:
		return
	var cue: Dictionary = _cues.get(_music_cue, {})
	var remaining: float = player.stream.get_length() - player.get_playback_position()
	var crossfade: float = float(cue.get("loop_crossfade", 0.0))
	var tail: float = float(cue.get("tail_fade", 0.0))
	if crossfade > 0.0 and remaining <= crossfade:
		_music_cycle_done = true
		_crossfade(_music_players, "music", _music_cue, 0.0, crossfade, true)
	elif tail > 0.0 and remaining <= tail:
		_music_cycle_done = true
		_fade(player, SILENT_DB, remaining, true)
		if cue.has("repeat_after"):
			_repeat_music_after(_music_cue, remaining + float(cue["repeat_after"]))


func _repeat_music_after(cue_id: String, seconds: float) -> void:
	var token: int = _music_token
	await get_tree().create_timer(seconds, false).timeout # Pausing the game pauses the rest too.
	if token == _music_token:
		_crossfade(_music_players, "music", cue_id, 0.0, MUSIC_REPEAT_FADE, true)


## The cue on the active music slot, or "" when music is off (for tests and debugging).
func get_music_cue() -> String:
	return _music_cue


## Adds or replaces a music state. Variants: [{cue, min_intensity}].
func register_music_state(state_id: String, variants: Array) -> void:
	var sorted: Array = variants.duplicate(true)
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("min_intensity", 0.0)) < float(b.get("min_intensity", 0.0)))
	_music_states[state_id] = sorted


## Adds or replaces a cue (used by the AI music sheet and by tests).
func register_cue(cue_id: String, cue: Dictionary) -> void:
	_cues[cue_id] = cue


func _variant_for_intensity() -> String:
	var variant: Dictionary = _current_variant()
	if variant.get("underscore", false) and float(get_setting("volume_play_music")) <= 0.0:
		return "" # Music during play switched off: ambience only.
	return str(variant.get("cue", ""))


func _current_variant() -> Dictionary:
	var effective: float = minf(_music_intensity, float(get_setting("music_intensity_cap")))
	var chosen: Dictionary = {}
	for variant: Dictionary in _music_states.get(_music_state, []):
		if effective + 0.0001 >= float(variant.get("min_intensity", 0.0)):
			chosen = variant
	return chosen


## Extra level for the state's variant: an underscore sits its own
## "volume_db" below the cue, scaled by the music-during-play setting.
func _variant_db() -> float:
	var variant: Dictionary = _current_variant()
	if not variant.get("underscore", false):
		return 0.0
	return float(variant.get("volume_db", 0.0)) + linear_to_db(maxf(float(get_setting("volume_play_music")), 0.0001))


## True when the music playing now is a quiet underscore under play.
func is_underscore_playing() -> bool:
	return bool(_current_variant().get("underscore", false)) and not _music_cue.is_empty()


func get_active_music() -> AudioStreamPlayer:
	return _music_players[_slots["music"]]


## 0 = restrained (dark, filtered), 1 = full. Clamped by the music_intensity_cap setting.
func set_music_intensity(value: float, fade_seconds: float = 2.0) -> void:
	_music_intensity = clampf(value, 0.0, 1.0)
	var effective: float = minf(_music_intensity, float(get_setting("music_intensity_cap")))
	var cutoff: float = MUSIC_DARK_HZ * pow(LOWPASS_OPEN_HZ / MUSIC_DARK_HZ, effective)
	if _music_lowpass != null:
		_tween(_music_lowpass, "cutoff_hz", cutoff, fade_seconds)
	if not _music_state.is_empty():
		_crossfade(_music_players, "music", _variant_for_intensity(), _variant_db(), MUSIC_VARIANT_FADE)


## One-shot musical transition on the Music bus, layered over any music bed.
func play_stinger(cue_id: String) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = _play_cue_2d(cue_id)
	if player != null:
		var duck_db: float = float(_cues[cue_id].get("duck_ambience_db", 0.0))
		if duck_db < 0.0:
			_duck_ambience(duck_db, player.stream.get_length())
	return player


func _duck_ambience(duck_db: float, hold_seconds: float) -> void:
	var bus: int = AudioServer.get_bus_index("AmbienceBed")
	var tween: Tween = _new_tween(AudioServer)
	var set_db := func(db: float) -> void: AudioServer.set_bus_volume_db(bus, db)
	tween.tween_method(set_db, AudioServer.get_bus_volume_db(bus), duck_db, 1.5)
	tween.tween_interval(maxf(hold_seconds - 3.0, 0.0))
	tween.tween_method(set_db, duck_db, 0.0, 3.0)


# ===========================================================================
# Sound effects
# ===========================================================================

## Plays a non-positional one-shot. Returns the player (freed when finished).
func play_sfx(cue_id: String) -> AudioStreamPlayer:
	return _play_cue_2d(cue_id)


## Plays a one-shot at a world position with distance attenuation.
func play_sfx_3d(cue_id: String, world_position: Vector3) -> AudioStreamPlayer3D:
	var cue: Dictionary = _get_cue(cue_id)
	if cue.is_empty():
		return null
	var player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	player.name = "SFX3D_" + cue_id
	player.stream = _cue_stream(cue_id, cue)
	player.bus = cue.get("bus", "SFX")
	player.max_distance = float(cue.get("max_distance", 25.0))
	player.unit_size = float(cue.get("unit_size", 3.0))
	player.attenuation_filter_cutoff_hz = 6000.0 # Distant sources sound duller.
	add_child(player)
	player.global_position = world_position
	_start_one_shot(player, cue)
	return player


func _play_cue_2d(cue_id: String) -> AudioStreamPlayer:
	var cue: Dictionary = _get_cue(cue_id)
	if cue.is_empty():
		return null
	var player: AudioStreamPlayer = _new_player(cue.get("bus", "SFX"), "SFX_" + cue_id)
	player.stream = _cue_stream(cue_id, cue)
	_start_one_shot(player, cue)
	return player


## Applies cue volume and the startle accessibility option, plays, and frees on finish.
func _start_one_shot(player: Node, cue: Dictionary) -> void:
	var target_db: float = float(cue.get("volume_db", 0.0))
	var softened: bool = cue.get("startle", false) and get_setting("reduce_startling_audio")
	if softened:
		target_db += STARTLE_REDUCTION_DB
		player.set("volume_db", SILENT_DB)
	else:
		player.set("volume_db", target_db)
	player.connect("finished", player.queue_free)
	player.call("play")
	if softened:
		_fade(player, target_db, STARTLE_FADE_IN)


# ===========================================================================
# Dialogue and subtitles
# ===========================================================================

func has_line(line_id: String) -> bool:
	return _lines.has(line_id)


func get_line(line_id: String) -> Dictionary:
	return _lines.get(line_id, {}).duplicate()


func get_scene_lines(scene_id: String) -> Array:
	return _scenes.get(scene_id, []).duplicate()


## Voice clip for a line, or null if it has not been generated yet. When the
## speaker uses a voice variant (the female player voice), that clip plays,
## falling back to the main clip if the variant was not generated.
func get_voice_stream(line_id: String) -> AudioStream:
	var path: String = get_voice_path(line_id)
	return load(path) if not path.is_empty() else null


## The res:// path of the clip get_voice_stream() plays for a line, or "".
func get_voice_path(line_id: String) -> String:
	var line: Dictionary = _lines.get(line_id, {})
	if line.is_empty():
		return ""
	return get_voice_path_for_variant(line_id, str(_voice_variants.get(line["speaker"], "")))


## The clip a line plays with a given variant ("" for the main voice), whatever
## variant the speaker uses now. The character creator previews voices with it.
func get_voice_path_for_variant(line_id: String, variant: String) -> String:
	var line: Dictionary = _lines.get(line_id, {})
	if line.is_empty():
		return ""
	if not variant.is_empty():
		var variant_path: String = "%s/%s/%s/%s.ogg" % [VOICE_DIR, line["chapter"], variant, line_id]
		if ResourceLoader.exists(variant_path):
			return variant_path
	var path: String = "%s/%s/%s.ogg" % [VOICE_DIR, line["chapter"], line_id]
	return path if ResourceLoader.exists(path) else ""


## Makes a speaker use one of its VOICE_VARIANTS ("" for the main voice).
func set_voice_variant(speaker: String, variant: String) -> void:
	if variant.is_empty() or not variant in VOICE_VARIANTS.get(speaker, []):
		_voice_variants.erase(speaker)
	else:
		_voice_variants[speaker] = variant


func get_voice_variant(speaker: String) -> String:
	return str(_voice_variants.get(speaker, ""))


func _on_protagonist_profile_changed() -> void:
	# The profile's female/male choice picks the psychiatrist's voice.
	set_voice_variant("player", "female" if ProtagonistProfile.gender() == "female" else "")


## Plays one line and shows its subtitle for exactly as long as the clip plays.
## Unvoiced lines still show their subtitle, for an estimated reading time.
## Awaitable; returns false if the line was stopped or replaced before it ended.
## Pass `emitter` to voice the line from a character in the world.
func play_line(line_id: String, emitter: Node3D = null) -> bool:
	var line: Dictionary = _lines.get(line_id, {})
	if line.is_empty():
		push_warning("AudioDirector: unknown dialogue line '%s'" % line_id)
		return false
	stop_dialogue()
	_current_line_id = line_id
	_current_line_token = _dialogue_token
	_set_dialogue_duck(true)
	var stream: AudioStream = get_voice_stream(line_id)
	var duration: float
	if stream != null:
		var player: Node = AudioStreamPlayer3D.new() if emitter != null else AudioStreamPlayer.new()
		player.name = "Voice_" + line_id
		player.set("stream", stream)
		player.set("bus", "Voice")
		(emitter if emitter != null else self).add_child(player)
		player.connect("finished", _on_voice_finished.bind(player, line_id, _current_line_token))
		player.call("play")
		_current_voice = player
		duration = stream.get_length()
	else:
		push_warning("AudioDirector: no voice clip for '%s'; showing subtitle only" % line_id)
		duration = reading_seconds(line["text"])
		get_tree().create_timer(duration, false).timeout.connect(
				_on_unvoiced_timeout.bind(line_id, _current_line_token))
	EventBus.subtitle_shown.emit(line_id, line["speaker_name"], line["text"], duration)
	var completed: bool = false
	while true:
		var result: Array = await _line_done
		if result[0] == line_id:
			completed = result[1]
			break
	_release_duck_if_quiet()
	return completed


## Plays every line of a narrative scene in order. Awaitable.
func play_scene(scene_id: String, emitters: Dictionary = {}) -> void:
	var line_ids: Array = _scenes.get(scene_id, [])
	if line_ids.is_empty():
		push_warning("AudioDirector: unknown or empty narrative scene '%s'" % scene_id)
		return
	begin_conversation()
	for index: int in line_ids.size():
		var line_id: String = line_ids[index]
		if not await play_line(line_id, emitters.get(_lines[line_id]["speaker"])):
			break # Stopped or replaced by another line.
		if index < line_ids.size() - 1:
			var token: int = _dialogue_token
			await get_tree().create_timer(LINE_GAP_SECONDS, false).timeout
			if token != _dialogue_token:
				break # Dialogue was stopped or restarted during the pause.
	end_conversation()


## The voiced line for this speaker saying exactly this text, or "".
func find_line(speaker: String, text: String) -> String:
	return str(_text_index.get(speaker + "\u001f" + text, ""))


## The psychiatrist's spoken question for an interview choice, or "".
func find_choice_line(patient_id: String, choice_id: String) -> String:
	return str(_choice_index.get(patient_id + ":" + choice_id, ""))


## Keep recordings first. Only authored speaking roles can use system speech.
## Untagged captions and narrator descriptions stay silent without a clip.
static func system_voice_id(voices: Array, role: String, female: bool) -> String:
	if role != "player" and not role.begins_with("staff_") and not role.begins_with("pt_") and not role.begins_with("wr_"):
		return ""
	var preferred: Array = ["Samantha", "Karen", "Moira"] if female else ["Daniel", "Rishi", "Reed"]
	if role == "staff_sitter_adler":
		preferred = ["Rishi", "Reed", "Daniel"]
	elif role == "pt_elias_ward":
		preferred = ["Reed", "Daniel", "Rishi"]
	elif role.begins_with("wr_"):
		var first: int = role.hash() % preferred.size()
		preferred = preferred.slice(first) + preferred.slice(0, first)
	var best: String = ""
	var rank: int = preferred.size() + 1
	for voice: Dictionary in voices:
		var language: String = str(voice.get("language", "")).to_lower().replace("_", "-")
		var id: String = str(voice.get("id", ""))
		if language.get_slice("-", 0) != "en" or id.is_empty():
			continue
		var score: int = preferred.size()
		for i: int in preferred.size():
			if str(voice.get("name", "")).begins_with(preferred[i]):
				score = i
				break
		if score < rank:
			best = id
			rank = score
	return best


func _start_speech(role: String, text: String) -> bool:
	if role.is_empty() or not Settings.get_value("conversation_speech") or DisplayServer.get_name() == "headless":
		return false
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return false
	var volume: int = roundi(100.0 * float(get_setting("volume_master")) * float(get_setting("volume_voice")))
	if volume <= 0:
		return false
	var female: bool = role in ["staff_bennett", "pt_mara_ellis"]
	if role == "player":
		female = get_voice_variant("player") == "female"
	elif role.begins_with("wr_"):
		female = WardRounds.get_case(role).get("patient", {}).get("sex", "") == "female"
	var id: String = system_voice_id(DisplayServer.tts_get_voices(), role, female)
	if id.is_empty():
		return false
	DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_ENDED, _speech_ended)
	DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_CANCELED, _speech_ended)
	_speech_token = _current_line_token
	_set_dialogue_duck(true)
	DisplayServer.tts_speak(text, id, volume, 1.0, 1.0, _speech_token)
	return true


func _speech_ended(token: int) -> void:
	if token != 0 and token == _speech_token:
		_speech_token = 0
		_finish_line(_current_line_id, true, token)


func _notification(what: int) -> void:
	if _speech_token == 0:
		return
	if what == NOTIFICATION_PAUSED:
		DisplayServer.tts_pause()
	elif what == NOTIFICATION_UNPAUSED:
		DisplayServer.tts_resume()


## Completion follows the system voice. A watchdog prevents a driver that
## drops its callback from locking the interview. Silent lines use reading time.
func play_text(speaker_name: String, text: String, role: String = "") -> bool:
	if text.strip_edges().is_empty():
		return true
	stop_dialogue()
	_text_serial += 1
	var line_id: String = "text:%d" % _text_serial
	_current_line_id = line_id
	_current_line_token = _dialogue_token
	var speaking: bool = _start_speech(role, text)
	var duration: float = reading_seconds(text)
	if speaking:
		duration = maxf(duration, text.split(" ", false).size() * 0.45)
	var timeout: float = duration * 2.0 + 3.0 if speaking else duration
	get_tree().create_timer(timeout, false).timeout.connect(_on_unvoiced_timeout.bind(line_id, _current_line_token))
	EventBus.subtitle_shown.emit(line_id, speaker_name, text, duration)
	var completed: bool = false
	while true:
		var result: Array = await _line_done
		if result[0] == line_id:
			completed = result[1]
			break
	if speaking:
		_release_duck_if_quiet()
	return completed


## Subtitle time for unvoiced text: about 0.4 s a word, 2 to 12 s.
static func reading_seconds(text: String) -> float:
	return clampf(text.split(" ").size() * 0.4, 2.0, 12.0)


func begin_conversation() -> void:
	_conversations += 1


func end_conversation() -> void:
	_conversations = maxi(0, _conversations - 1)


## True while a line plays or a conversation holds the voice channel.
func is_voice_busy() -> bool:
	return is_dialogue_playing() or _conversations > 0


## Waits until no line or conversation holds the voice channel, up to
## `timeout` seconds. Returns false on timeout.
func wait_for_voice_idle(timeout: float = 60.0) -> bool:
	var waited: float = 0.0
	while is_voice_busy():
		if waited >= timeout:
			return false
		await get_tree().create_timer(0.1, false).timeout
		waited += 0.1
	return true


## Ducks (true) or restores (false) music and ambience around speech.
func _set_dialogue_duck(active: bool) -> void:
	active = active or (not _narration_id.is_empty() and not _narration_paused)
	_dialogue_ducked = active
	var seconds: float = DIALOGUE_DUCK_ATTACK if active else DIALOGUE_DUCK_RELEASE
	_tween(_music_duck, "volume_db", DIALOGUE_DUCK_MUSIC_DB if active else 0.0, seconds)
	_update_ambience_duck(seconds)


## The ambience duck is the sum of the dialogue duck and the music context's duck.
func _update_ambience_duck(seconds: float) -> void:
	var duck_db: float = (DIALOGUE_DUCK_AMBIENCE_DB if _dialogue_ducked else 0.0) + _context_ambience_db
	_tween(_ambience_duck, "volume_db", duck_db, seconds)


## Restores the mix shortly after speech ends, unless another line starts
## (the pause between lines in a scene must not pump the music).
func _release_duck_if_quiet() -> void:
	var token: int = _dialogue_token
	await get_tree().create_timer(LINE_GAP_SECONDS + 0.25).timeout
	if token == _dialogue_token and _current_line_id.is_empty():
		_set_dialogue_duck(false)


func is_dialogue_playing() -> bool:
	return not _current_line_id.is_empty()


## Stops the current line (e.g. the player skipped it). Its subtitle clears.
func stop_dialogue() -> void:
	var line_token: int = _current_line_token
	_dialogue_token += 1
	if _current_line_id.is_empty():
		return
	var line_id: String = _current_line_id
	if is_instance_valid(_current_voice):
		_current_voice.queue_free()
	_finish_line(line_id, false, line_token)


func _on_voice_finished(player: Node, line_id: String, line_token: int) -> void:
	player.queue_free()
	_finish_line(line_id, true, line_token)


func _on_unvoiced_timeout(line_id: String, line_token: int) -> void:
	_finish_line(line_id, true, line_token)


func _finish_line(line_id: String, completed: bool, line_token: int) -> void:
	if _current_line_id != line_id or _current_line_token != line_token:
		return # Already stopped or replaced.
	if _speech_token != 0:
		_speech_token = 0
		DisplayServer.tts_stop()
	_current_line_id = ""
	_current_line_token = 0
	_current_voice = null
	EventBus.subtitle_cleared.emit(line_id)
	EventBus.dialogue_line_finished.emit(line_id, completed)
	_line_done.emit(line_id, completed)


# ===========================================================================
# Narrative events
# ===========================================================================

func has_event(event_id: String) -> bool:
	return _events.has(event_id)


func _on_narrative_event_fired(event_id: String, payload: Dictionary) -> void:
	trigger_event(event_id, payload)


## Runs the audio actions mapped to an explicit narrative event. Events without
## audio are ignored. payload.position (Vector3) makes SFX positional.
func trigger_event(event_id: String, payload: Dictionary = {}) -> void:
	var generation: int = _event_generation
	var elapsed: float = 0.0
	for action: Dictionary in _events.get(event_id, []):
		var at: float = float(action.get("at", 0.0))
		if at > elapsed:
			await get_tree().create_timer(at - elapsed).timeout
			elapsed = at
		if generation != _event_generation:
			return
		if action.has("sfx"):
			if payload.get("position") is Vector3:
				play_sfx_3d(action["sfx"], payload["position"])
			else:
				play_sfx(action["sfx"])
		elif action.has("stinger"):
			play_stinger(action["stinger"])
		elif action.has("music"):
			play_music(action["music"])
		elif action.has("music_state"):
			set_music_state(action["music_state"])
		elif action.has("music_context"):
			start_music_context(action["music_context"])
		elif action.has("end_music_context"):
			end_music_context(action["end_music_context"])
		elif action.has("stop_music"):
			stop_music(float(action["stop_music"]))
		elif action.has("intensity"):
			set_music_intensity(float(action["intensity"]))
		elif action.has("line"):
			play_line(action["line"])
		elif action.has("scene"):
			# Let a conversation already on screen finish instead of cutting it off.
			await wait_for_voice_idle()
			if generation == _event_generation:
				play_scene(action["scene"])


## Drops event actions still waiting to run (a delayed cue, a scene waiting
## for a conversation to end) and stops the current line. Loading a save does
## this, so audio from the abandoned moment never plays over the loaded one.
func cancel_pending_events() -> void:
	_event_generation += 1
	stop_dialogue()


# ===========================================================================
# Internals
# ===========================================================================

func _setup_buses() -> void:
	_ensure_bus("Music", "Master")
	_ensure_bus("Ambient", "Master")
	_ensure_bus("AmbienceBed", "Ambient") # Internal: ducking and night filtering, no slider.
	_ensure_bus("SFX", "Master")
	_ensure_bus("Voice", "Master")
	_ambience_lowpass = _bus_effect("AmbienceBed", AudioEffectLowPassFilter.new()) as AudioEffectLowPassFilter
	_ambience_lowpass.cutoff_hz = LOWPASS_OPEN_HZ
	_music_lowpass = _bus_effect("Music", AudioEffectLowPassFilter.new()) as AudioEffectLowPassFilter
	_music_lowpass.cutoff_hz = LOWPASS_OPEN_HZ
	_ambience_duck = _bus_effect("AmbienceBed", AudioEffectAmplify.new()) as AudioEffectAmplify
	_music_duck = _bus_effect("Music", AudioEffectAmplify.new()) as AudioEffectAmplify
	_sfx_reverb = _bus_effect("SFX", AudioEffectReverb.new()) as AudioEffectReverb
	_voice_reverb = _bus_effect("Voice", AudioEffectReverb.new()) as AudioEffectReverb
	for effect: AudioEffectReverb in [_sfx_reverb, _voice_reverb]:
		effect.dry = 1.0
		effect.wet = 0.0


## Creates the bus if a bus layout did not already define it. Sends must point
## to an earlier bus, so callers create parents first.
func _ensure_bus(bus_name: String, send: String) -> void:
	var index: int = AudioServer.get_bus_index(bus_name)
	if index < 0:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, send)


func _bus_effect(bus_name: String, effect: AudioEffect) -> AudioEffect:
	var bus: int = AudioServer.get_bus_index(bus_name)
	for index: int in AudioServer.get_bus_effect_count(bus):
		var existing: AudioEffect = AudioServer.get_bus_effect(bus, index)
		if existing.get_class() == effect.get_class():
			return existing
	AudioServer.add_bus_effect(bus, effect)
	return effect


func _load_cues() -> void:
	var data: Dictionary = _read_json(CUES_PATH)
	_cues = data.get("cues", {})
	_locations = data.get("locations", {})
	_events = data.get("events", {})
	_load_cue_sheet_music(data)
	# The AI-generated score lives in its own sheet so it can be regenerated
	# and approved independently of the procedural effects.
	if FileAccess.file_exists(AI_MUSIC_CUES_PATH):
		var ai: Dictionary = _read_json(AI_MUSIC_CUES_PATH)
		_cues.merge(ai.get("cues", {}), true)
		_events.merge(ai.get("events", {}), true)
		_load_cue_sheet_music(ai)
		for location_id: String in ai.get("location_music", {}):
			if _locations.has(location_id):
				for shift: String in ai["location_music"][location_id]:
					_locations[location_id].get(shift, {})["music_state"] = ai["location_music"][location_id][shift]
	for cue_id: String in _cues:
		var paths: Array = _cues[cue_id].get("streams", [_cues[cue_id].get("stream", "")])
		for path: String in paths:
			if not ResourceLoader.exists(path):
				push_error("AudioDirector: cue '%s' stream not found: %s" % [cue_id, path])


func _load_cue_sheet_music(data: Dictionary) -> void:
	var states: Dictionary = data.get("music_states", {})
	for state_id: String in states:
		register_music_state(state_id, states[state_id])
	_music_contexts.merge(data.get("music_contexts", {}), true)


func _load_narrative() -> void:
	for file_name: String in DirAccess.get_files_at(NARRATIVE_DIR):
		if not file_name.ends_with(".json") or file_name.begins_with("._"):
			continue # "._*" are macOS AppleDouble metadata, not narrative data.
		var data: Dictionary = _read_json(NARRATIVE_DIR.path_join(file_name))
		var speakers: Dictionary = data.get("speakers", {})
		for scene: Dictionary in data.get("scenes", []):
			var ids: Array = []
			for line: Dictionary in scene.get("lines", []):
				_lines[line["id"]] = {
					"id": line["id"], "chapter": data.get("chapter", ""), "speaker": line["speaker"],
					"speaker_name": speakers.get(line["speaker"], line["speaker"]), "text": line["text"],
				}
				var key: String = str(line["speaker"]) + "\u001f" + str(line["text"])
				if not _text_index.has(key) or not file_name.begins_with("voice_"):
					_text_index[key] = line["id"]
				if line.has("dialogue_choice"):
					_choice_index[str(line["dialogue_choice"])] = line["id"]
				ids.append(line["id"])
			_scenes[scene["id"]] = ids


func _read_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("AudioDirector: cannot parse %s" % path)
		return {}
	return parsed


func _get_cue(cue_id: String) -> Dictionary:
	if not _cues.has(cue_id):
		push_warning("AudioDirector: unknown cue '%s'" % cue_id)
		return {}
	return _cues[cue_id]


func _new_player(bus_name: String, player_name: String) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.name = player_name
	player.bus = bus_name
	add_child(player)
	return player


## One-shot stream for a cue. Cues with "streams" (several takes) become an
## AudioStreamRandomizer that picks a take and varies pitch, so repeated
## footsteps or key presses never sound machine-gunned.
func _cue_stream(cue_id: String, cue: Dictionary) -> AudioStream:
	if not cue.has("streams"):
		return load(cue["stream"])
	if not _randomizers.has(cue_id):
		var randomizer: AudioStreamRandomizer = AudioStreamRandomizer.new()
		randomizer.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
		randomizer.random_pitch = float(cue.get("random_pitch", 1.05))
		randomizer.random_volume_offset_db = float(cue.get("random_volume_db", 1.5))
		for path: String in cue["streams"]:
			randomizer.add_stream(-1, load(path))
		_randomizers[cue_id] = randomizer
	return _randomizers[cue_id]


## Two-slot crossfade used by ambience, its detail layer and music. Same cue:
## only retargets volume, unless `restart` (a repeat crossfading into its own
## start). `layer` is a key of _slots.
func _crossfade(players: Array[AudioStreamPlayer], layer: String, cue_id: String, target_db: float,
		fade_seconds: float, restart: bool = false) -> void:
	var slot: int = _slots[layer]
	var current: AudioStreamPlayer = players[slot]
	var cue: Dictionary = _cues.get(cue_id, {})
	var stream_path: String = cue.get("stream", "")
	target_db += float(cue.get("volume_db", 0.0))
	if not restart and current.playing and current.stream != null and current.stream.resource_path == stream_path:
		if layer == "music" and _music_cue != cue_id: # Catching a pass that was fading out.
			_music_token += 1
			_music_cue = cue_id
			_music_cycle_done = false
		_fade(current, target_db, fade_seconds)
		return
	if layer == "music":
		_music_token += 1
		_music_cue = cue_id if not cue.is_empty() else ""
		_music_cycle_done = false
	for player: AudioStreamPlayer in players: # Includes a slot still fading out.
		if player.playing:
			_fade(player, SILENT_DB, fade_seconds, true)
	if cue.is_empty():
		return
	slot = 1 - slot
	var incoming: AudioStreamPlayer = players[slot]
	var stream: AudioStream = load(stream_path)
	if cue.get("loop", false) and "loop" in stream:
		stream.set("loop", true)
	incoming.stream = stream
	incoming.volume_db = SILENT_DB
	incoming.play()
	_fade(incoming, target_db, fade_seconds)
	_slots[layer] = slot


## Fades in perceptual (linear gain) space so fade-ins don't jump at the end.
func _fade(player: Node, to_db: float, seconds: float, stop_after: bool = false) -> void:
	var tween: Tween = _new_tween(player)
	var set_db := func(gain: float) -> void: player.set("volume_db", linear_to_db(maxf(gain, 0.0001)))
	tween.tween_method(set_db, db_to_linear(player.get("volume_db")), db_to_linear(to_db), maxf(seconds, 0.01))
	if stop_after:
		tween.tween_callback(player.call.bind("stop"))


func _tween(target: Object, property: String, value: float, seconds: float) -> void:
	var tween: Tween = _new_tween(target)
	tween.tween_property(target, property, value, maxf(seconds, 0.01)).set_trans(Tween.TRANS_SINE)


func _new_tween(target: Object) -> Tween:
	var previous: Tween = _tweens.get(target)
	if previous != null and previous.is_valid():
		previous.kill()
	var tween: Tween = create_tween()
	_tweens[target] = tween
	return tween


# ===========================================================================
# Offline chapter recap narration (owned by CutsceneDirector)
# ===========================================================================

## Starts one validated authored narration clip. No gameplay dialogue event is
## emitted: actors must not lip-sync the third-person narrator.
func play_narration(track: Dictionary) -> bool:
	stop_narration()
	var path: String = str(track.get("audio_path", ""))
	var imported: bool = not path.is_empty() and ResourceLoader.exists(path)
	if not path.begins_with("res://audio/narration/") or (not imported and not FileAccess.file_exists(path)):
		return false
	# Exported resources may exist only through their import remap. Raw OGG
	# loading also permits offline authoring and the temporary QA stimulus.
	var stream: AudioStream = load(path) as AudioStream if imported else AudioStreamOggVorbis.load_from_file(path)
	if stream == null or stream.get_length() <= 0.0 or stream.get_length() > 120.0:
		return false
	stop_dialogue()
	_narration_id = str(track.get("id", ""))
	_narration_length = stream.get_length()
	_narration_finished = false
	_narration_paused = false
	_narration_voice = _new_player("Voice", "RecapNarration")
	_narration_voice.stream = stream
	_narration_voice.finished.connect(_on_narration_finished)
	_narration_voice.play()
	_set_dialogue_duck(true)
	return true

func _on_narration_finished() -> void:
	_narration_finished = true
	if is_instance_valid(_narration_voice):
		_narration_voice.queue_free()
	_narration_voice = null
	_narration_id = ""
	_set_dialogue_duck(is_dialogue_playing())

## Release the owned duck on every exit, including a failed start and pause.
func stop_narration() -> void:
	var was_active: bool = not _narration_id.is_empty() or is_instance_valid(_narration_voice)
	if is_instance_valid(_narration_voice):
		_narration_voice.stop()
		_narration_voice.queue_free()
	_narration_voice = null
	_narration_id = ""
	_narration_finished = true
	_narration_paused = false
	_narration_length = 0.0
	if was_active:
		_set_dialogue_duck(is_dialogue_playing())

func pause_narration(paused: bool) -> void:
	_narration_paused = paused
	if is_instance_valid(_narration_voice):
		_narration_voice.stream_paused = paused
		_set_dialogue_duck(is_dialogue_playing())

## Caption clock follows audio playback (latency compensated), not frame time.
func narration_position() -> float:
	if _narration_finished:
		return _narration_length
	if not is_instance_valid(_narration_voice):
		return 0.0
	var position: float = _narration_voice.get_playback_position()
	if not _narration_paused:
		position += AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
	return clampf(position, 0.0, _narration_length)

func narration_finished() -> bool:
	return _narration_finished

func narration_length() -> float:
	return _narration_length
