# Story cutscenes: painted New Game opening and chapter openings (Claude Code, 2026-12-25)

Bi (2026-12-25, project thread "Open the game with story cutscenes"): "improve even more especially graphics and story line - the game starting now has like no story. it would be useful to start with the cut scenes we discussed earlier remember we made them with images and we can just add subtitles". Graphics and gameplay are handled in the thread "Make the game more compelling"; this branch is the story and cutscenes only.

## What changed

- Branch `claude/story-cutscenes` from `main` `555a6fc`.
- New Game prologue `cs_ch01_prologue` now plays six of Bi's painted alternate Chapter 1 illustrations (new folder `assets/cutscenes/static_gn_v1/ch01_alt/`, byte-identical, imported with `tools/cutscenes/import_static_graphic_novel.py --chapter1-alternates`) with six new narrated, subtitled lines (`ch1_pro2_*` in `data/narrative/prologue_ch1.json`, clips in `audio/voice/ch1/`). It replaced five greybox renders with dry lines; the old lines and clips are removed, the plates are kept.
- Chapter 2–5 openings `cs_ch0N_title` now show the painted title panel with two narrated lines each (`data/narrative/opening_chN.json`, clips in `audio/voice/chN/`).
- Recaps trimmed: Chapter 1 recap starts at panel 04, Chapters 2–5 at panel 02, so no image plays at both ends of a chapter.
- Tests updated: `tests/qa/test_cutscenes.py` (recap tail + opening coverage, new prologue test), `scripts/tests/test_presentation.gd` (prologue), `scripts/tests/test_cutscene.gd` (chapter openings).
- `docs/CUTSCENES.md` has a new section; `audio/manifest.json` and `docs/AUDIO_MANIFEST.md` regenerated with `tools/audio/build_manifest.py`.

## Pending Bi

- Review the 14 new narration lines and the opening sequence (preview video and stills in `/mnt/project-files/story_cutscenes/`). They are story narration, marked `NOT_CLINICAL`, and play in the campaign on this branch because Bi asked for them; change the wording in the narrative JSON and re-voice with `tools/audio/generate_voice.py <line ids>` if Bi asks.
- The painted art shows one fixed female protagonist, so a male psychiatrist sees her in the opening (as in the recaps already). A fix needs new art, which only Bi can approve.
- Listening and visual check on the Mac.

## Local-only dependencies

Voicing used `tools/audio/models/vits-piper-en_US-ljspeech-high` (not committed) and `sherpa-onnx==1.13.8` in a scratch venv (not in `tools/audio/requirements.txt`).
