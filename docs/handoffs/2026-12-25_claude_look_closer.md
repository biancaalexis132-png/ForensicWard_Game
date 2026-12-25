# 2026-12-25 · Claude Code · Look closer (room details)

Branch `claude/look-closer`, from `main` `555a6fc`. This is the "gameplay is kinda dry" half of Bi's 2026-12-25 message. Notes live here because #153, #155 and #156 already edit the shared handoff docs.

## Finding

Chapter 1's clinical wing had six usable props:

- two EHR terminals;
- two documents;
- the W0-B access panel;
- the sign-out board.

Between objectives, walking into a room gave the player nothing to do.

## What this adds

- `data/room_details.json`: 12 lookable props in `zone_clinical_wing`. Each entry has an id, a prop node, a title, the text and a review status. All 12 are PENDING.
- `scripts/world/RoomDetails.gd`: puts an "Look at …" Interactable on each listed prop. The collision box is sized like `ImportedInteractable`. Pressing E opens the info panel, unvoiced. Props that are already usable are skipped.
  - Gating copies the WardRounds pattern: a line plays if it is APPROVED, or if the build is a prototype build and the line is not REJECTED.
  - `validate()` is checked by the test.
- `AuthoredWorld.build_zone` calls `RoomDetails.attach(root, zone_id)` right after `SetDressing.attach`, so dressing props such as the corridor notice board can be looked at.
- `scripts/tests/test_room_details.gd` (5 tests): data validity, every prop found, usable props left alone, the panel opens with no state change, and gating.
- Review sheet: `docs/handoffs/2026-12-25_claude_look_closer_review.md`, also at `/mnt/project-files/room_details/look_closer_review.md`.

No clues, flags, trust, saves, audio or clinical content. Patients and patient rooms are deliberately left out.

## Tests

- Full QA on this branch: game 489/0, audio 1760/0, QA 19/0/0, GLB 211/0, Chapter 1 sequence done. Focused test_room_details 5/0, test_set_dressing 2/0 (its "not interactive" check now allows a look).

## Approval

- Bi approved all 12 lines on 2026-12-25 ("they are great"). They are now `APPROVED` and play in validated builds too. Add a line to `docs/clinical_review_log.md` once no other open PR is editing it.

## Pending (superseded)

- Bi approves or edits the 12 lines. On approval, set `review_status` to `APPROVED` and log it in `docs/clinical_review_log.md` once that file is free.
- Possible next step: more details in the historic wing once #153 merges, and lines for other chapters.
