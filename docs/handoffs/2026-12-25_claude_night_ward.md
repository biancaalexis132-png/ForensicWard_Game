# 2026-12-25 · Claude Code · The ward by day and by night

Branch `claude/night-ward`, from `main` `555a6fc`. This is round 3 of Bi's "make even better". Notes are here because #153, #155 and #156 edit the shared handoff docs.

## Finding

Only the outdoor sun changed between shifts (`CampusBackdrop`). Every interior light stayed the same, so the night shift in Chapter 1 looked exactly like the day: sign-out, the intercom, and the W0-B investigation all happened under full lights.

## What this adds

- `scripts/world/WardLighting.gd` (new, a child of `AuthoredWorld`, added in `_ready`).
  - It applies a day or night profile on `shift_changed`, on `game_loaded`, and whenever the set of lights changes as zones stream in.
  - Lights are grouped by the `ENV_*` scene they sit in. Each light's built energy and colour are stored as metadata, so profiles never compound.
  - `FlickerLight` keeps its flicker pattern; only its `base_energy` level follows the room.
  - Unshaded ceiling panels (`M_Emissive_LightPanel` on `ENV_*_Ceiling`) are dimmed and tinted through a surface override.
  - The ambient energy and colour come from a duplicated Environment, because the scene's resource is shared.
- `data/ward_lighting.json`, with two profiles:
  - Day: the office and archive are slightly warmer and the interview room slightly cooler.
  - Night: the corridor drops to 30% and cool, the nursing station holds at 80% and warm, offices and the archive go to about 20% and warm, patient rooms to 10% and blue, and the ambient fill drops to 0.13 and cool.
  - Scenes that aren't listed are never touched: the historic wing, Ward Zero, and any anomaly lighting.
- `AuthoredWorld._ready`: one added line.
- `scripts/tests/test_ward_lighting.gd` (3 tests).
- Captures in `docs/environment_review/night_ward/`, day and night for the corridor, office and nursing station. They come from the Linux Compatibility renderer, where glow makes the panels look brighter than they will on the Mac.

No audio, dialogue, clinical content or save state.

## Tests

- Full QA on this branch: game 487/0, audio 1760/0, QA 19/0/0, GLB 211/0, Chapter 1 sequence done. Focused test_ward_lighting 3/0.

## Next

- Bi: on the Mac, check that the night corridor is moody but still easy to walk.
