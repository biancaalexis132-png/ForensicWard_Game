# Chapter 1 story scenes (Claude Code, 2026-12-25)

Bi approved the painted opening ("yes approve") and asked to "make even better". The coordinator's reading: keep the story's pull after the opening, starting with Chapter 1, using the existing art.

- Branch `claude/story-scenes-ch1`, stacked on `claude/story-cutscenes` (PR #158, not merged yet). PR targets that branch; retarget to `main` once #158 merges.
- New: `scripts/cutscene/StoryScenes.gd`, `story_beat` trigger in `CutsceneRegistry.gd`, three `data/cutscenes/cs_ch01_scene_*.json`, `data/narrative/scenes_ch1.json` (6 lines, `NOT_CLINICAL`, voiced with the approved Piper narrator), `beat_b5_records` in `data/story_chapter1.json`, `scripts/tests/test_story_scenes.gd`. Main: `STORY_SCENE` state, `is_presentation_busy()`, StoryScenes child (high-conflict file, small edit).
- Pending Bi: wording of the 6 lines; previews in `/mnt/project-files/story_cutscenes/chapter1_story_scenes_*`. Mac look and listen.
- Next: same treatment for Chapters 2–5 at their plot turns if Bi wants it; their beats are in `data/story_chapterN.json`. Reveal panels (Ch4 p05/p08, Ch5 p06/p07) must stay after their scenes.
