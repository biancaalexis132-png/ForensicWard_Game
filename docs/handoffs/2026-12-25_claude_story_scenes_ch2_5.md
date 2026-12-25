# Chapter 2–5 story scenes (Claude Code, 2026-12-25)

Continues Bi's "make even better": the Chapter 1 story-scene treatment (PR #161) applied to Chapters 2–5. The coordinator gave the go-ahead to do it as a separate draft PR; the 20 new lines still need Bi's review.

- Branch `claude/story-scenes-ch2-5`, stacked on `claude/story-scenes-ch1` (#161), which is stacked on `claude/story-cutscenes` (#158). Merge order: #158, #161, then this PR; retarget each to `main` as the one below it merges.
- No engine changes. New: ten `data/cutscenes/cs_ch0[2-5]_scene_*.json`, `data/narrative/scenes_ch2.json`..`scenes_ch5.json` (20 lines, `NOT_CLINICAL`, voiced with the approved Piper narrator, clips in `audio/voice/chN/`), manifest. Seven new beats in `data/story_chapter2..5.json` that only set a flag (`beat_ch2_mara_referred`, `beat_ch2_lobby_ajar`, `beat_ch2_hours_unaccounted`, `beat_ch3_route_repeat`, `beat_ch4_loop_briefed`, `beat_ch5_room_two_states`, `beat_ch5_care_called`); three scenes reuse existing beats (`beat_ch3_open_threshold`, `beat_ch4_personal_call`, `beat_ch4_repetition_observed`), whose actions are unchanged.
- Art: the owner's chapter panels, unchanged and single-layer. The Chapter 2 lobby scene reuses the alternate Chapter 1 panel 07 (locked security door), since Chapter 2 has no door panel. Chapter 2 panel 05 (logs with a patient's name and seclusion entries) is kept away from the "missing hours" line on purpose. Thin strip panels (Ch2 p07, Ch3 p07, Ch5 p03/p04) are not used.
- Tests: `test_story_scenes.gd` and `tests/qa/test_cutscenes.py` now cover all 13 scenes.
- Pending Bi: wording of the 20 lines; previews in `/mnt/project-files/story_cutscenes/chapters2to5_story_scenes_*`. Mac look and listen.
- Rollback: delete the ten scene files and the seven beats; nothing else depends on them.
- Tests: see the 2026-12-25 Chapter 2–5 entry in `docs/AI_HANDOFF.md` Log (full QA stages pass after one fix: `source_scene_id` set from the screenplay scene ids).
