class_name StoryScenes
extends Node
## StoryScenes: plays a chapter's short story scenes (cutscenes with trigger
## "story_beat") after the story beat they follow has fired.
##
## A beat can fire in the middle of a conversation or while a voiced line is
## still playing, so the scene waits in a queue until nothing else is on screen,
## no zone transition is running and no dialogue is playing, then plays after a
## short pause. The queue is saved, so a scene due when the game was saved still
## plays after loading. A scene writes no story, clinical or evidence state:
## the beat it follows already did whatever the story needed.

const SAVE_KEY: String = "story_scenes"
## Seconds the screen must stay clear before a queued scene starts.
const SETTLE_SECONDS: float = 1.2

## Main (or anything with is_presentation_busy() and a ChapterDirector child).
var host: Node = null
var _pending: Array[String] = []
var _clear_for: float = 0.0


func _ready() -> void:
	EventBus.story_beat_fired.connect(_on_story_beat_fired)
	SaveManager.register_provider(SAVE_KEY, self)


func _exit_tree() -> void:
	if EventBus.story_beat_fired.is_connected(_on_story_beat_fired):
		EventBus.story_beat_fired.disconnect(_on_story_beat_fired)
	SaveManager.unregister_provider(SAVE_KEY)


func get_pending() -> Array[String]:
	return _pending.duplicate()


func _on_story_beat_fired(beat_id: String) -> void:
	var chapter: ChapterDirector = host.get_node_or_null("ChapterDirector") as ChapterDirector if host != null else null
	if chapter == null:
		return
	var id: String = CutsceneRegistry.story_beat_cutscene(chapter.get_chapter_id(), beat_id)
	if not id.is_empty() and not id in _pending:
		_pending.append(id)


func _process(delta: float) -> void:
	advance(delta)


## Steps the queue by `delta` seconds. Returns the id of the scene it started, or "".
func advance(delta: float) -> String:
	if _pending.is_empty():
		return ""
	if host == null or bool(host.call("is_presentation_busy")) or AudioDirector.is_dialogue_playing():
		_clear_for = 0.0
		return ""
	_clear_for += delta
	if _clear_for < SETTLE_SECONDS:
		return ""
	_clear_for = 0.0
	var id: String = _pending.pop_front()
	EventBus.ui_panel_requested.emit(CutsceneDirector.PANEL_ID, {"cutscene_id": id})
	return id


# --- Save provider ----------------------------------------------------------------

func to_save_data() -> Dictionary:
	return {"pending": _pending.duplicate()}


func validate_save_data(data: Variant) -> bool:
	return data is Dictionary and data.get("pending", []) is Array


func load_save_data(data: Dictionary) -> void:
	_pending.clear()
	_clear_for = 0.0
	for id: Variant in data.get("pending", []):
		if id is String and not CutsceneRegistry.get_cutscene(id).is_empty() and not id in _pending:
			_pending.append(id)


func reset_state() -> void:
	_pending.clear()
	_clear_for = 0.0
