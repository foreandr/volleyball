# Volleyball

- For release UI changes run `python tools/test_release_ui.py --render` from the checkout. Inspect the two window sizes, navigation failures, runtime diagnostics, screenshots and six-on-six frame times in the printed output directory. The input checks use simulated controller buttons, keyboard keys and mouse events in disposable profiles.

- After changing a serve or spike pose, equipped Studio animation, approach timing, contact detection, or swing playback, run `python tools/test_swing.py` from the game checkout. Read the per-case results in the printed report directory. When fixing a video-reported defect, add the failing play and a measurable assertion for the relevant joint, frame or ball contact, show that it catches the defect, then rerun the suite. Keep free balls separate from verified attack contacts.

- Read the indoor practice baseline in GAME_DESIGN.md before changing a drill. Build new indoor drills on scenes/indoor_practice.tscn and its controller. Update the baseline in the same commit when shared behavior changes.

- Share applicable drill behavior across all drills through common code. Fix shared camera, replay, editing, setup persistence, and diagnostics at their source. Keep each drill's saved setup independent.

- Godot 4.6 / GDScript, Compatibility renderer. Keep character assets and saves independent from FightLab and Alien Optimization.
- Implement the requested change, run a focused check, commit, and launch a fresh maximized game window at the exact scene and state most recently changed. Verify the playable handoff before sending the GitHub commit. Preserve the real career save when jumping to a review checkpoint. For a Block Defense Lab handoff, load the player's saved setup through the normal scenario controls, including rotations, pass quality, attack tempos and repeat. Keep benchmark presets in separate test launches. Close all previous Volleyball game instances for each playable handoff. Leave the new instance as the only Volleyball game window. Defer broad tests and documentation until requested.
- Use in-game captures, licensed photography or artist-made art for imagery. Do not use AI-generated images.
- Drive CPU athletes with the same inputs, movement and contact rules as a human athlete. Keep shot selection and input timing in the AI. Do not add CPU-only velocity, hit, or scoring overrides.
- Keep the UI minimal. No unsolicited instructions, explanatory copy, view buttons or metadata.
- Use the shared MenuPresentation dialog theme for every new in-game modal. Give actions clear button labels and visible keyboard/controller focus. Use the destructive action style and default to Cancel for deletion.
- Use the user-supplied Goalkeeper Idle animation as the default ready stance.
- For every authored animation, review the entire motion from front and side, including transitions, balance, contacts and recovery. Judge whether a professional in that sport would recognize believable technique. Fix problems before calling the animation finished; report limitations honestly.
- Reuse tools/animation_author.gd and per-animation recipes for body-part targets and timing. Convert model-space targets to bone-parent coordinates. Keep feet planted when the action requires it. Never copy an entire authoring implementation for a new animation.
- Keep new animation lists empty until an actual authored clip exists for that exact move type.
- For pass iterations, edit JSON recipes while the preview runs; it reloads within 0.4 seconds without resetting camera, feed or playback. Do not restart or rebake unrelated clips for pose tweaks. Compact variants can inherit an existing recipe with `extends`, shared phase values in `defaults`, and overrides in `poses` (`ready`, `prepare`, `approach`, `contact`, `follow`, `recover`, `end`). An array of recipes in one JSON file creates a batch. `tools/build_pass_batch.gd -- <ids...> --out=res://work/pass-batch` bakes selected recipes when a saved resource is needed. Use the existing focused check and front/side review only for changed motions; no full editor import or repeated screenshot batches for routine tweaks.
- Keep `user://preview_setup.cfg` intact during iterations. It restores placement, camera and ball settings. Relaunch through `work/launch_preview.gd` when available; do not use old QA launchers that overwrite the user's setup. Checks that save preview settings must redirect `StorySession.preview_path` into `work/`.

- Push each project update to GitHub and report its verified commit SHA to the user.

- Reuse the shared practice kit, Xbox glyph bindings, gameplay pause menu, indoor court equipment and tryout movement helpers in new gameplay chapters. Use the gameplay_pause scene group for additional standalone gameplay scenes. Carry forward cart pickup, rim-entry scoring, movement limits and space-making huddles when those interactions recur.

- Use player_ground_controls.gd for manually controlled ground movement in drills, career and match play. Check analog steering, LT facing the ball while shuffling, RT sprint and LT+RT fast shuffle through the playable entry point when adding a mode or changing movement. Keep sport-specific actions in the mode controller.

- Update MECHANICS.md whenever a gameplay change adds or changes an interaction. Identify the modes that use it and distinguish proposed mechanics from implemented ones.

Before every change, consult GAME_DESIGN.md and MECHANICS.md. Check every affected UI surface, including replay and pause overlays, for shared Xbox button glyphs and the keyboard-prompt preference.
Persist player-adjustable drill settings in user data and restore them across launches and build iterations. Use new defaults only when a saved value is absent.

For every new career, tournament, match, or drill scene, consult the shared court behavior in GAME_DESIGN.md. A change to a shared feature applies to every mode that uses it. Check those callers, including CPU demos and human play. Reuse the implementation and saved options. Document any intentional mode-specific exception.
Before every change, read the applicable GAME_DESIGN.md baseline and MECHANICS.md entries. When the user specifies an enduring rule (always, usually, whenever, or equivalent), record its scope, defaults and exceptions in GAME_DESIGN.md in the same change. Update the existing rule when refined. Validate new modes against it.
Use run.ps1 -Scene res://scenes/<scene>.tscn for playable Windows handoffs. It preserves the VolleyballPractice audio mixer identity. Check live audio at the output device when changing contact sounds.
For changes affecting shared court behavior, identify the applicable sections of GAME_DESIGN.md and MECHANICS.md and their shared implementation before editing. Include the affected playable modes and observed regression results at handoff. Run tools/check_court_feedback.gd for flight, landing or new drill work.

## Before every game change

Read the relevant parts of [GAME_DESIGN.md](GAME_DESIGN.md) and [MECHANICS.md](MECHANICS.md) before editing. Use the questions below on the actual scene being changed. For each applicable behavior, find its shared implementation and trace the scene into it. At handoff, identify the entry points exercised and any checks still open.

- **Modes and ownership.** Where else can this action happen? Trace career, standalone drills, CPU demos, human turns, tournaments and replay as applicable. Fix the common owner when the rule is shared.
- **Sound.** Which contacts should be audible here? In the attacking drill listen for the spike and floor impact, with the pass and set silent. Check saved mute and volume settings, then listen through the normal Windows launcher.
- **Contact and animation.** Which authored reception-grid cell, toss, set, swing, serve or dig actually plays? Check a human and a CPU rep. Watch the hands meet the ball, the release and the recovery at normal speed. Check for sliding, snapping and changes in body scale.
- **Movement and control.** Can the human steer throughout the rep and recovery? Does the CPU run or shuffle back with planted steps? Check LT facing, RT sprint, combined sprint-shuffle, jump and smooth turns. Route around carts, posts, benches and other people.
- **Mechanics and grading.** Do the instruction, highlighted target, physical hitbox, timing window and score agree? Try a perfect release, an early or late release and no input. Apply skill, stamina and momentum through the shared calculations where relevant.
- **Ball feedback.** Follow one ball from toss through pass, set, attack and first floor contact. Check its projected landing ring after each touch and the correct sideline/endline flash on both an in and an out ball.
- **Controller and HUD.** Use the current Xbox binding glyphs. Check the controlled athlete’s surname and stamina ring, hold progress, and signed early/late timing in milliseconds. Verify hold-to-enter fills, fades and transfers control immediately.
- **Coaching.** Does the active coach face the participant and receive the correct outcome event once for either a CPU or human turn? Respect the drill’s praise cadence, roughly 75% reaction chance and feedback toggle. Check compact bubbles and gestures. New graded drills use the shared success and miss cues from the attempt's final result. Background coaches communicate through animation.
- **Gym and people.** Count everyone, including spectators, for the 15–20-person triad gym. Check bench conversations and background pepper from the gameplay camera. Pepper partners should catch and wait when play approaches. Check carts, collection routes, clothing contact and seated feet.
- **Drill lifecycle.** Watch the demo, enter midway, miss, succeed, finish, pause with Start, restart, leave and resume at the saved story node. Check the new player starts at the first target and the outgoing player visibly clears the station.
- **Proof and handoff.** Run the applicable regression check, launch the playable scene and review a fresh recording. For a shared behavior, exercise another caller. Record exactly what passed, what remains unverified and the pushed commit. Leave the game open at the changed drill.

Treat spoken gameplay callouts in user-provided recordings as change requests. Review the audio and the corresponding frames. Before editing, show the user the timestamped transcript and list every gameplay issue or requested change you will address. Mark unclear audio explicitly and preserve the speaker's wording where audible. At handoff, report what was fixed and what remains open.

When the user says “always,” “usually,” or “whenever,” update the matching design rule with its scope and exceptions. Add a regression check when the same behavior has broken across modes. Keep future-feature notes separate from shipped behavior.
For timed contacts, verify the fading result on early and late misses as well as on Perfect, Good and Bad contacts. A miss that bypasses the hitbox still needs visible feedback. See Universal contact timing feedback in GAME_DESIGN.md.

Every user-facing gameplay handoff includes an evidence checklist. Record the build, scene, test and observed result for Windows game output, mapped animation playback, timing fade in/out, the controlled athlete's stamina ring and the reception hold meter. Mark any failed, untested or out-of-scope items explicitly. A saved volume value or playback event alone cannot verify audible output.

Windows audio QA checks stereo channel gains on the active game session and measures the default output during live contact and the paused preview. Include WindowsGameAudio.exe alongside packaged Windows builds. Rebuild the checked-in helper after editing its C# source with csc /target:winexe /out:tools\WindowsGameAudio.exe tools\WindowsGameAudio.cs.
Review fps_warning and fps_critical in the playable session log at each gameplay handoff. Investigate repeated in-focus drops against the 60 FPS target; distinguish startup, transitions and concurrent test workloads.
Bound headless Godot checks with `--quit-after` or a process timeout, and close the checks you started before live FPS verification. An assertion can leave a headless test running.
