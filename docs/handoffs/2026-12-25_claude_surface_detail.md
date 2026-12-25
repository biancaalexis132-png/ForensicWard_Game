# 2026-12-25 · Claude Code · Surface detail: screens, certificates, notice boards

Branch `claude/surface-detail`, from `main` `555a6fc`. This is the graphics part of Bi's 2026-12-25 request ("improve even more especially graphics… the game play now is kinda dry"). The opening cutscenes and story belong to the "Open the game with story cutscenes" thread (`claude/story-cutscenes`). No files overlap. Notes live here because #153, #155 and #156 already edit the shared handoff docs.

## What was flat

Walking the first stretch after New Game showed several flat surfaces:

- Every EHR terminal and the crash-trolley defibrillator showed a plain teal rectangle.
- Both office certificates were blank white.
- The nursing-station notice board held blank paper.

The built models have no UVs on these faces, so a texture can't be assigned to them directly.

## What this adds

- `scripts/world/SurfaceDetail.gd` (new, static). It matches mesh names and material names, then lays a thin textured quad 1.2 mm in front of the matching face. Screens get a quad on both sides and are unshaded (backlit). Each terminal also gets a faint shadowless cyan spill on its desk (OmniLight3D, range 1.1 m, energy 0.25). The script is idempotent and changes no game state.
- `AuthoredWorld.build_zone` calls `SurfaceDetail.apply(root)` after `EnvironmentFinish.apply(root)`, so set-dressing props get the art too. That includes the corridor notice board from #151 and any props from #153.
- Four textures in `assets/textures/surface_detail/`, imported with mipmaps:
  - EHR lock screen;
  - defibrillator standby;
  - certificate of specialist training;
  - ward notice board: hand hygiene, fire action, rota grid, ward meeting, incident reporting.
- The textures are drawn by `tools/textures/make_surface_detail.py`. They are original art with generic signage only, and contain no patient names, clinical content or real organisations.
- `scripts/tests/test_surface_detail.gd` (4 tests).
- Before and after captures in `docs/environment_review/surface_detail/`. They come from the Linux Compatibility renderer and are not Mac acceptance.

## Not done

- Patient rooms look dim. An earlier probe showed their lamps run at full strength, and the darkness comes from the accent wall. They have no exterior windows, so daylight would be fake.
- No new audio, because `audio/manifest.json` is being edited by the cutscene thread.

## Next

- Full QA on this branch: game 488/0, audio 1760/0, QA 19/0/0, GLB 211/0, Chapter 1 sequence done. Focused test_surface_detail 4/0.
- Bi: look on the Mac. The quads are thin, so check them from close up and at an angle.
