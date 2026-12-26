# Basement atmosphere and torch (Claude Code, 2026-12-26)

Thread: "Make the game more compelling". Bi: "approved continue improving" (2026-12-25 23:53); the coordinator suggested leading with visible graphics and things for the player to do.

## Done
- **PR #170 `claude/basement-atmosphere`** (draft, CI green): `PeriodFinish.gd` ages historic-sublevel and Ward Zero finishes (generated `assets/textures/period_finish/grime.png` from `tools/textures/make_period_grime.py`) and adds dust particles under each lamp; `WardLighting` "period" profile dims the fill and adds haze while the player is down there. Test `test_period_finish` 5/0. Full QA with main after #167: game 526/0, audio 1868/0, QA 19/0/0, GLB 211/0.
- **`claude/basement-torch`** (this branch): `PlayerTorch.gd`, a SpotLight3D on the player camera; F (`torch` action) works only in the historic sublevel and Ward Zero, refuses upstairs with a notice, goes off on the way back up, one hint per session, nothing saved. `rendering/limits/opengl/max_lights_per_object=16` so Compatibility doesn't drop ceiling lamps when the torch is on (Forward+ on the Mac is unaffected). Test `test_player_torch` 5/0. Full QA: game 526/0, audio 1868/0, QA 19/0/0, GLB 211/0.
- Stills: `docs/environment_review/period_finish/before_after.png`, `docs/environment_review/player_torch/torch_off_on.png` (the torch still includes #170's look). Compatibility renderer only; Mac not run.

## Next
- Bi to look and merge; the two branches touch different files and merge together cleanly (checked locally).
- No dialogue or clinical content in either.
