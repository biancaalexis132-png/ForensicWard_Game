# 2026-12-25 Claude handoff: Chapter 3 "eleven minutes"

Branch `claude/ward-zero-clock`, from main `555a6fc`. Owner request: "approved now make it even better" (Bi, 2026-12-25 04:42 UTC). The shared handoff docs are left untouched while other open PRs edit them.

## What changed

- `data/world_chapter3.json`: `IR_Clock` (the Interview Room A wall clock) is now a story terminal.
- `data/story_chapter3.json`, additions only:
  - beat `beat_ch3_phone_time` (when `ch3_debrief_done`) with a notification;
  - interaction `interaction_ch3_phone_time` with three valid options, setting `ch3_time_logged`, `ch3_time_checked` or `ch3_time_reset`;
  - a Hale staff line for `ch3_time_logged`, placed before his `ch3_returned` line.
- `data/acknowledgements.json`: `ack_ch3_time_logged` (Chapter 4, Hale), approved by Bi (2026-12-25 20:19 UTC).
- Voice: 8 new Chapter 3 clips recorded with the repo pipeline (`extract_voice_lines.py`, `generate_voice.py`, `build_manifest.py`). Only this change's lines were added. The extractor also proposes clips for existing Chapter 1 background staff (Adler, two nurses, housekeeping) that have no voice profile; I left those out because they're another workstream's.
- New `scripts/tests/test_ch3_phone_time.gd` (6 tests).

No objectives change, so this is optional and never blocks progress. No clues, trust, save fields or clinical effects.

## Voice pipeline notes for the next session

- `sherpa-onnx` 2.x breaks `generate_voice.py` ("up and down must be >= 1"). Pin `sherpa-onnx<1.13` (1.12.40 works).
- The models go in `tools/audio/models/`, which is gitignored. A symlink there is not ignored, so never commit one.

## Review

The sheet is `docs/handoffs/2026-12-25_claude_phone_time_review.md`, 9 lines, approved by Bi on 2026-12-25 at 20:19 UTC.
