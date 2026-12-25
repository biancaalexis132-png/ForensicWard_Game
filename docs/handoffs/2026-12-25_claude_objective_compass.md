# 2026-12-25 · Claude Code · Objective pointer (easier investigations, second pass)

Branch `claude/objective-compass`, from `main` `555a6fc`. Notes live here because draft PRs #153, #155 and #156 already edit the shared handoff docs (one-PR-edits-shared-docs rule); fold this into them once those merge.

## Review of main at `555a6fc` (requested by Bi, 2026-12-25)

- Merged since the last Claude work: #149 lighting baseline, #151 corridor detail, #152 character creator (merged 2026-11-06), #154 Codex live Naomi handover framing (2026-12-20).
- Full game suite on `555a6fc`: **484 passed, 0 failed**. No `ERROR:` lines. One known `WARNING` in chapter-close tests: the Chapter 2 title card is still playing when the test closes the chapter seconds later, so the recap is skipped. This is a test-speed artefact (real play spends far longer than the 20 s card) and needs no fix.
- Open drafts: #153 (Codex: nursing station, office and historic-wing set dressing, which was my planned next step, so I did not duplicate it), #155 (voices), #156 (stacked on #155; interview framing). All merge cleanly with main.

## What this branch adds

- `scripts/ui/ObjectiveCompass.gd` (new): a small gold arrow and "Room · N m" at the top centre of the HUD that turns toward the same objective star the map shows (`FloorPlan.snapshot(...).objective`).
  - It shows for 8 s when a new objective arrives, then hides. It shows again only after 75 s without a new objective.
  - It hides while a panel or menu is open, which also pauses the 75 s clock. It hides within 2.5 m of the objective, and when the objective is on another floor or has no place.
  - When it is hidden it does no floor-plan work, so idle cost is nil on the 8 GB Mac.
- `scripts/ui/HUD.gd`: creates the pointer, hides it with the crosshair, adds `get_objective_compass()`.
- `scripts/tests/test_objective_compass.gd` (4 tests): timing, pointing at the map's star (ahead and after turning), panels hide it and pause the clock, close-by distance. No game state changes.
- Review capture: `docs/environment_review/objective_compass/compass_corridor.png` (Compatibility renderer, Linux; not Mac acceptance).

No dialogue, clinical content or save fields. No new setting: `Settings.gd` is edited by #155, so a toggle can follow once that merges.

## Tests

- Focused: test_objective_compass 4/0.
- Full QA (`tests/qa/run.py`) on this branch: game 488/0, audio 1760/0, QA 19/0/0, GLB 211/0, Chapter 1 audio sequence done. Main alone: 484/0.

## Next

- Bi: judge on the Mac whether the timing (8 s, then 75 s) feels right.
- After #155 merges: optional setting to turn the pointer off.
