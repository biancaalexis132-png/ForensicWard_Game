# 2026-12-25 · Claude Code · Chapter 1 phone call (a decision between objectives)

Branch `claude/phone-call`, from `main` `555a6fc`. This is round 3 of "make even better": something to decide between Chapter 1 objectives. Notes are here because other open PRs edit the shared handoff docs.

## What this adds

- `data/world_chapter1.json`: `NS_Phone` becomes a `story_terminal` titled "Nursing station phone". If #160 also merges, its look-only description for the phone steps aside, because RoomDetails skips props that are already usable.
- `data/story_chapter1.json`, additions only:
  - beat `beat_ch1_phone_rings`: when Elias's note is saved, it shows the notification;
  - interaction `interaction_ch1_relative_call`: two refused choices that give feedback and keep the call open, and two choices that close it (flag `ch1_phone_message_taken` or `ch1_phone_call_back`);
  - one Naomi `staff_lines` entry for `ch1_phone_message_taken`, placed before the existing note line.
- `scripts/tests/test_ch1_phone_call.gd` (4 tests).
- Review sheet: `docs/handoffs/2026-12-25_claude_phone_call_review.md`, also at `/mnt/project-files/phone_call/phone_call_review.md`.

The `story_chapter1.json` file is already `clinical_review_status: PENDING`. These lines need Bi's approval before the PR leaves draft.

## Tests

- Full QA on this branch: GLB 211/0 and QA 19/0/0. The game suite has 2 known failures in `test_voiced_dialogue`: the new passages have no recorded clips yet. They get recorded with `tools/audio/extract_voice_lines.py` and `generate_voice.py` once Bi approves the wording, so no clip is recorded twice. `test_campaign` now checks that the original beats keep their ids and order. Focused test_ch1_phone_call 4/0.

No new save fields; flags go through the existing story-flag state. No clues, trust or clinical effects.
