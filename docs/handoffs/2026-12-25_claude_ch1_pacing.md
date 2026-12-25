# Chapter 1 pacing fixes from a combined playthrough (Claude Code, 2026-12-25)

Bi asked to "make it even better". The coordinator suggested checking how the open PRs feel together. PRs 157 to 164 were merged on a local test branch (not pushed) and Chapter 1 was played from New Game to the recap by a scripted player, in real time, logging every screen, line, scene, beat and notice.

Found and fixed here (branch `claude/ch1-pacing`, from `main`):
- **The intercom came too late.** It fired 15 game minutes (about 60 s of play) after night began, so a player walking straight to the W0-B door read the door log first and heard the intercom afterwards. `beat_b6_intercom` now waits 5 minutes (about 20 s), so the call comes while the player is on the way and the night story scene plays before they reach the door. Checked in the replay: intercom at 18.7 s after the sign-out board closes, scene then, door after.
- **The ward round gate was a surprise.** Chapter 1 can't close until 5 ward-round patients have accepted plans, but no objective said so; the player found out from a notice at the final sign-out. `obj_sign_out` and `obj_end` now mention it (EHR, Ward round). Objective ids and conditions are unchanged.
- **The blocked notice read "A and B and C and D and E".** `WardRounds.blocked_message` now lists names as "A, B, C, D and E".

Reported to the thread "Make the game more compelling" (fixed there): PRs 160 and 164 both used NS_Phone; PR 164 lacked voice clips. PR 161 now matches 164's `test_campaign` check; `data/story_chapter1.json` still needs "keep both beats" for whichever merges second.

Tests (Godot 4.7, Linux, headless, on the combined branch with this change): `test_ward_rounds` 11/0, `test_sprint3` 18/0, `test_anomaly` 15/0, `test_campaign` 26/0 (that isolated run ended with `4 resources still in use at exit`, which also turns up now and then in other isolated runs). Mac not run.

Not changed, and noted for Bi: the ward round is 5 full workups. A short line from Naomi about it at the handover would help, but her lines are voiced and approved, so that needs Bi's say.
