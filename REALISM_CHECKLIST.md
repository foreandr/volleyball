# Live volleyball realism checklist

Target near-photoreal live play across indoor, beach, and grass. Judge the work from the normal playing camera, with readable ball contact and a 60 FPS target. Check an item only when its scope has been tested. Record the verification run or reference clip for completed work.

The indoor lighting, floor and jersey shading first pass shipped in `c56a69a`. The checklist covers remaining work and repeatable release checks.

First completed motion pass. The visual spring was exercised at 30 Hz and 60 Hz with a run, hard stop, descent, landing, and teleport. Match replay interpolation, rewind, older replay fallback, and return to live play passed the focused check. The hem solver matched the previous offsets over 480 moving samples and ran in 33.3 ms total versus 44.0 ms in that isolated check. The full-match tests used 12 athletes and 48 spectators. The latest build recorded a 16.68 ms median and a 22.61 ms p95 in the repeat run. Another run recorded a 26.94 ms p95. GPU p95 stayed below 6.6 ms, but the full frame times were variable, so there is no clean 60 FPS sign-off. The bench CSV, audit log and motion clip are in `work/live-graphics` on the development machine.

## Production and review

- [ ] Capture a native gameplay baseline for indoor sixes, beach, and grass with the normal playing camera.
- [ ] Save a comparable approach, swing, block, dig, serve and landing from real rallies.
- [ ] Fix the roster, camera, viewport, crowd and render settings for image comparisons.
- [ ] Profile live rallies separately from replay, recording, shader warm-up and loading.
- [ ] Keep a visual reference board for lighting, athletes, court surfaces and broadcasts.
- [ ] Review the ball and player silhouettes at gameplay distance before close-ups.
- [ ] Compare normal-speed motion before judging slow motion.
- [ ] Track clips by scene, timestamp, frame and commit so regressions can be reproduced.
- [ ] Keep the live 60 FPS target explicit for every graphics change.
- [ ] Keep one playable showcase per surface and review the result before expanding content.

## Athlete faces and bodies

- [ ] Check head shape and neck transitions on several height and weight presets.
- [ ] Improve face topology around eyelids, lips, nose, cheeks and ears.
- [ ] Review eyes from front and side, including iris depth, lids, blinking and gaze.
- [ ] Support distinct eye shapes and a wide range of facial structures.
- [ ] Keep hairlines above the intended ear area on cropped cuts.
- [ ] Fit each beard to the cheeks, jaw, chin and neck without obvious gaps.
- [ ] Use believable skin color, roughness and detail at close and gameplay distances.
- [ ] Check hands, knuckles, nails and palm detail during setting, serving and blocking.
- [ ] Check face and limb shading across pale and dark complexions in sun and shade.
- [ ] Check calves, shoulders and forearms under muscular load without changing collision geometry.
- [ ] Assess suitable licensed athlete meshes and hair packs before replacing any production asset.
- [ ] Build character LODs with the same recognizable face, silhouette and kit colors.

## Hair, clothing and secondary motion

- [x] Keep the existing hem, strap and procedural hair systems as the integration points.
- [x] Add bounded cloth response to braking, direction changes and landings.
- [x] Make loose jerseys move more than fitted or tucked jerseys.
- [ ] Check shorts leg openings during jumps, dives, shuffles and split landings.
- [ ] Tune jersey hems through acceleration, plant, airborne movement and recovery.
- [ ] Make straps and shoulder cloth follow raised arms without popping or passing through skin.
- [ ] Verify sleeve and elbow-pad motion across body builds.
- [ ] Give supported hair tips inertia while keeping roots and very short cuts anchored.
- [ ] Benchmark imported hairstyle cloth or bone support on cuts that actually need it.
- [ ] Check buns and tied hair through a jump and land without visible scalp separation.
- [ ] Keep athletic secondary motion subtle and localized to the loaded tissue.
- [ ] Check hair and clothing render weights across different screen distances.
- [ ] Reset motion on teleports, roster swaps and long stalls.
- [ ] Keep paused replay frames visually stable while scrubbing and returning to live play.
- [ ] Check clothing intersections across hands, torso, sleeves, pads and shorts.
- [ ] Use distance-based update rates where motion remains readable.

## Footwork and body weight

- [ ] Establish a repeatable outside hitter approach, swing and landing for review.
- [ ] Measure planted foot slip during a full-speed right-handed and left-handed approach.
- [ ] Review acceleration, weight transfer and the last two steps at normal speed.
- [ ] Keep a pin hitter on the diagonal approach when the set arrives.
- [ ] Review broad-jump drift without passing the contact point.
- [ ] Align hips, torso and knees over the planted feet during braking.
- [ ] Keep knees tracking naturally in a blocker squat and landing.
- [ ] Review one-foot and two-foot landings across takeoff speeds.
- [ ] Review side shuffles, crossover steps, turns and backpedals with appropriate locomotion.
- [ ] Check sand and grass foot framing before adopting surface-specific gait differences.
- [ ] Remove visible pose snaps when control moves between authored clips and procedural adjustments.
- [ ] Review the full sequence from front and side on each authored animation pass.

## Attack, serve, block and defense

- [ ] Preserve the full spike backswing on both hands, including a shortened playback window for late approaches.
- [ ] Verify palm-to-ball contact from front and side on hard swings and rolls.
- [ ] Keep swing timing and ball release consistent across render rates.
- [ ] Read shoulder and torso rotation clearly for line, crosscourt, and seam shots.
- [ ] Keep follow-through continuous toward the appropriate hip.
- [ ] Review realistic topspin and float tosses, arm paths, and landings.
- [ ] Keep jump-block hands open and able to reach then press over the net.
- [ ] Watch wrist and elbow extension across strong and late one-hand blocks.
- [ ] Check net-side late-close footwork and blocker jump coordination.
- [ ] Use one committed dig action through contact and follow-through.
- [ ] Review dig entry, changing height, and recovery with real ball pressure.
- [ ] Verify a dive keeps a believable travel direction without a 180-degree snap.
- [ ] Review overhead sets, front and back bump sets, and emergency actions at game speed.
- [ ] Check ball roll, spin, floor bounce, tape deflection and wall contact visually and audibly.

## Indoor arena

- [ ] Compare believable window light, ceiling fill and warm court bounce on players.
- [ ] Check directional shadow shape and contact grounding around feet and the net.
- [ ] Measure baked versus existing lighting on an indoor test scene with suitable UV2 meshes.
- [ ] Validate distance-filtered maple grain at shallow angles and at native resolution.
- [ ] Tune varied floor varnish wear around approaches, attack lines and serving areas.
- [ ] Evaluate floor reflections under movement without distracting hot spots.
- [ ] Improve net cord, binding and antenna appearance without altering net collision.
- [ ] Refine masonry, wall pads, banners, bleacher surfaces and fixtures in the normal camera.
- [ ] Check digital scoreboard readability at match exposure.
- [ ] Keep benches, referee stand and substitute area legible during play.

Outdoor surface pass. Grass custom 6v6 and beach club 2v2, 3v3 and 4v4 loaded the continuous court and reached live play in the headless check. The stadium still loads its hard court. The native visual review and outdoor frame-time measurements are pending.

## Beach

- [x] Verify the playable beach entry point and normal beach roster sizes.
- [ ] Build a sunlit reference court with warm sand bounce on athletes.
- [ ] Create varied packed and loose sand using filtered terrain detail.
- [ ] Ground bare feet at rest, plant, toe-off and slide.
- [ ] Prototype footprint decals with depth cues, overlap and a bounded lifetime.
- [ ] Add localized sand sprays for jumps, braking and dives using measured event intensity.
- [ ] Tune beach ball lighting and visibility against sky, sand and spectators.
- [ ] Check hair and loose kit response to beach wind.
- [ ] Review hard sunlight and cloudy daylight without changing ball visibility.
- [ ] Benchmark a live beach rally with realistic crowd density.

## Grass

- [x] Verify the playable grass entry point and existing venue geometry.
- [ ] Build a reference park court with believable outdoor light and shadows.
- [ ] Add turf height and color variation at multiple scales.
- [ ] Place wear in serving lanes, approaches and common landing areas.
- [ ] Ground cleats and foot shadows on uneven-looking turf.
- [ ] Prototype subtle turf movement and clipped debris where visible.
- [ ] Keep lines and ball readable over greens and shadows.
- [ ] Use distance-based foliage and field detail with stable motion.
- [ ] Check brighter and overcast field conditions at gameplay exposure.
- [ ] Benchmark a live grass rally with spectators.

## Crowds, camera and presentation

- [ ] Check actual attendance against visible seats in representative venues.
- [ ] Keep near spectators varied, dressed casually, and watching play.
- [ ] Blend distant crowd detail without an obvious change during camera motion.
- [ ] Add restrained reaction timing for a kill, stuff block, long rally and ace.
- [ ] Keep normal gameplay camera motion predictable and the ball in frame.
- [ ] Check camera near net posts and stands for collision and occlusion.
- [ ] Compare window, fullscreen and ultrawide framing with HUD intact.
- [ ] Use more detailed close-ups for replay while preserving the same scene lighting.
- [ ] Keep live camera motion blur and depth cues compatible with tracking the ball.
- [ ] Preserve the FPS, clock and mute plate in normal gameplay.

## Sound and surface feel

- [ ] Compare shoe contact character on maple, sand and grass.
- [ ] Verify audible floor and wall impacts after blocks and hard swings.
- [ ] Keep spike sound synchronized with visible palm contact.
- [ ] Use distance and ambience for crowd, whistle and gym acoustics.
- [ ] Retain the quieter soundtrack for drills and scrimmages within the saved audio settings.
- [ ] Check surround or stereo balance with Windows loopback and the normal launcher.
- [ ] Review strong and soft contacts for appropriate dynamic range.
- [ ] Check mute and volume behavior after scene changes and direct launches.

## Performance and release gates

- [x] Log CPU render, GPU and wall-clock timings separately.
- [ ] Track median, p95, p99 and stalls across repeated comparable full rallies.
- [x] Compare one visible athlete with all 12 while accounting for continuing simulation.
- [ ] Measure the difference with and without recorder readback in separate runs.
- [ ] Review cold load and first-rally stalls separately from warmed-up play.
- [ ] Budget hair materials, transparent fill, mesh primitives and draw calls.
- [ ] Validate shaders with the installed renderer and record supported fallbacks.
- [ ] Check ball and hand ghosting before adopting temporal antialiasing.
- [ ] Check static net and court shimmer during pans at native and scaled resolutions.
- [ ] Run indoor 6v6, career drills, beach and grass through their normal entry points.
- [ ] Check pose and ball contact at lower render rates and with occasional stalls.
- [ ] Check replay, stamina display, timing feedback and the reception hold meter.
- [ ] Verify saved options, career progress, replays and drill setups survive updates.
- [ ] Record the test configuration, artifact paths, known issues and commit on each handoff.
- [ ] Check only one game window is open on the new build.


## Future match presentation

- [ ] Show small trait icons beneath players with exceptional volleyball strengths. Try a heavy topspin server, a quick lateral blocker, a high-contact hitter, or a reliable passer. Tie the icon to an actual trait or rating, show it at relevant moments, and keep the ball and timing meter readable. Consider a setting to hide the icons.
- [ ] Add crowd pressure during an away serve. From the serving player’s view, scale subtle camera shake and optional controller vibration with the actual crowd and its intensity. Test how Confidence or a composure trait can reduce the effect. Give players independent camera-shake and vibration controls.
