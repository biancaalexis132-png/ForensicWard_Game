# 2026-12-25 Claude handoff: look closer below the hospital

Branch `claude/basement-details`. Owner request: "i approve continue" (Bi, 2026-12-25 20:19 UTC), relayed as "continue with your next round of graphics and gameplay, starting where Chapters 2–5 feel driest". The shared handoff docs are left untouched.

## What changed

- `data/room_details.json`: adds 6 `zone_historic_sublevel` and 6 `zone_ward_zero` entries, all `PENDING` until Bi approves. As with every RoomDetails entry, they show in prototype builds and stay hidden in validated builds until approved.
- `scripts/world/SurfaceDetail.gd`: `apply(root, zone_id)` now skips `PERIOD_ZONES` (the historic sublevel and Ward Zero) and props whose name contains `_Offline`. This fixes a #159 bug: the old wing's rota board, census board and staff photograph were showing the modern ward notice and training-certificate art, and the research level's `PO_Terminal_Offline` was showing a lock screen.
- `scripts/world/AuthoredWorld.gd` passes `zone_id` to `SurfaceDetail.apply`.
- New `scripts/tests/test_basement_details.gd` (3 tests) and 2 new tests in `test_surface_detail.gd`.

Props whose look changes with an anomaly state group (for example `W0T_Wheelchair_Echo`, `Sign_W0_Cell_Displaced`, `IC_Chair_Moved`, `IR_Teleprinter`, `OM_ChartRecorder` and the stopped clocks) are left out on purpose. The test enforces this.

## Review

The sheet is `docs/handoffs/2026-12-25_claude_basement_details_review.md`, 12 lines, pending Bi. Once Bi approves, set `review_status` to `APPROVED` on these 12 entries.
