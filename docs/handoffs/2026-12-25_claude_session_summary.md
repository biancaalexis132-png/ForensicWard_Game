# 2026-12-25 Claude session summary: "Make the game more compelling" thread

This file stands in for the shared handoff docs, which other open PRs were editing at the time. Fold it into `docs/AI_HANDOFF.md`, `docs/AI_SESSION_HANDOFF.md` and `docs/AI_PROGRESS_TRACKER.md` once they're free.

## Merged into main (b4e338b) with Bi's approval
- #157 objective compass, #159 surface detail (screens, certificates, notice boards), #160 look closer in the clinical wing (12 lines), #163 night ward lighting, #164 Chapter 1 phone call plus Naomi's Chapter 2 follow-up (voiced), #165 Chapter 3 "eleven minutes" plus Hale's Chapter 4 acknowledgement (voiced).
- Main at b4e338b: full QA game 516/0, audio 1868/0, QA 19/0/0, GLB 211/0; CI green.

## Open
- #167 `claude/basement-details`: 12 look-closer details in the historic sublevel and Ward Zero, approved by Bi; plus the SurfaceDetail period-zone fix. CI green and ready; Bi merges it.
- `claude/ending-callbacks`: three Chapter 5 acknowledgements that pay off the Chapter 1 phone call and the Chapter 3 time note. `approved: false` until Bi reviews them. Voice them after approval.

## Workflow notes
- Merging: Bi merges, except where Bi explicitly hands merging to someone else for a named set of PRs.
- Voice pipeline: `python3 -m venv`, then `pip install -r tools/audio/requirements.txt "sherpa-onnx<1.13"`, and download the models listed in `tools/audio/generate_voice.py` into `tools/audio/models/`. Run `extract_voice_lines.py`, then `generate_voice.py`, then `build_manifest.py`. The extractor also proposes clips for 4 Chapter 1 background-staff lines (Adler, two nurses, housekeeping) that have no voice profile. Drop those from `voice_ch1.json` unless that workstream asks for them.
- When merging main into a branch that adds voice clips, union `audio/voice/voice_lines.json` by key, take main's manifest, then rerun `build_manifest.py`.
- Captures that change zones hang in the current probe approach (`use_connection` plus the FloorPlan loop). Test zone content by calling `AuthoredWorld.build_zone` directly, as `test_basement_details.gd` does.

## Ideas not started
- Many Chapter 2 to 5 choices have one right answer, with the others refused. More moments where every option is valid and comes back later would help, like the phone call and the eleven minutes.
- Ward Zero and the historic wing aren't covered by WardLighting's day and night changes. That's deliberate for now.
