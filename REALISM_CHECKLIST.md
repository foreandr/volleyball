# Live graphics and performance engineering plan

## Objective

Ship convincing live volleyball at 60 FPS across indoor, beach, and grass. Judge lighting, materials, animation, and ball readability in the normal playing camera during actual rallies. Replays add a separate close-up quality bar. They also provide a reproducible source for image comparisons.

Use the Xbox-style controls, existing match simulator, career saves, and editable replays. Preserve simulation rates and contact logic when tuning presentation. Keep the current Godot desktop renderer until a measured capability or performance limitation justifies a change.

## Current evidence

| Area | Status | Evidence and limits |
| --- | --- | --- |
| Indoor court and kit materials | Shipped, partial visual pass | `c56a69a` improved maple, varnish, lighting, and jersey finish. |
| Secondary motion | Shipped, partial motion pass | `27384f1` added cloth response and recorded bulk garment motion. The 30 and 60 Hz checks and legacy replay fallback passed. Imported hairstyle motion and full-motion art approval are open. |
| Outdoor court materials | Shipped, native approval open | `effaaa3` reached live play in headless grass 6v6 and beach 2v2, 3v3, and 4v4 tests. Native GPU captures now cover grass 6v6 and beach 2v2. Headless rallies completed through set or spike and multiple points in all four outdoor formats. Full-speed visual approval and release performance remain open. |
| Athlete skin and indoor fill | Shipped, partial visual pass | `8d85af6` corrected the packed roughness channel and compared matched poses on the GPU. The short 6v6 sample was 16.66 ms median and 17.92 ms p95. |
| Outdoor photographic environments | Shipped, release approval open | Grass and beach use matched photo backdrops, sun direction, and surface color and normal maps. Native 1920 x 1009 captures show the new environment from the live play camera. Beach tape has higher contrast. The Compatibility renderer has a calibrated SDR sky and sand exposure. Outdoor benches, crowd faces, full-motion review, and release frame timing remain open. |
| Full-release graphics and FPS | Open | There is no release sign-off on any surface. Most evidence comes from short indoor samples on one laptop. |

The first engineering pass added a match-startup trace, shared immutable athlete source meshes and shaders, and budgets full indoor sixes to 22 animated spectators. Other occupied seats still render and react. The 48-seat match went from 1,078 to 860 median draw calls and from about 4.0 million to 2.7 million median primitives. In short recorder-on diagnostics, scene build to first draw was 14.36 seconds before and 9.71 seconds after. The full frame-time gate remains open.

The next profiling pass captured 63.9 and 70.5 seconds of live indoor simulation. It found fixed-step catch-up on 39 of 40 baseline live frames above 33.33 ms. Staggering spectator updates reduced the crowd subsystem p95 from 1.806 to 0.631 ms in isolation. Wall-clock p95 stayed outside the release gate. Opt-in timing separates the match simulation from replay capture and the main live play stages. The local report is `work/live-graphics/long-match-profile.md`.

A follow-up removed repeated trajectory samples from the numerical arrival search. All 14,260 queried crossings matched exactly across a live serve and tape, cloth, and under-net cases. A repeated-scene pacing test found two swing outcomes that differed across 24 middle feeds. A six-case fresh-scene follow-up matched at 60 Hz, 120 Hz, and with 140 ms stalls, but produced only one attack contact across the six cases. Fixed-step gameplay sign-off still needs a larger fresh, deterministic contact matrix.

The outdoor art pass replaced placeholder trees with photographic backgrounds and blended the foreground into the panoramas. Native runs without screenshot readback measured 16.98 ms p95 and 19.88 ms p99 on grass 6v6, and 16.82 ms p95 and 17.02 ms p99 on beach 2v2. The samples contain 161 and 319 live frames, respectively. They do not satisfy the long-run requirement.

A fixed-step indoor fixture isolated CPU movement pose work from obstacle sweeps and tactical reads. Reusing shuffle scratch state and skeletal parent paths preserved 4,800 tested footwork poses and 260 hierarchy results exactly. On 294 live frames with matching flight and movement-call sequences, simulation p95 fell from 5.11 ms to 4.15 ms. The short fixture measures CPU cost with fixed simulation steps. It does not establish the real-time frame-delivery gate. A separate native real-time run covered 3,600 live frames at 16.84 ms p95 and 18.19 ms p99, with zero live frames above 33.33 ms. Seven ready-phase frames exceeded 33.33 ms and five point transitions contained more than 125 ms of simulation work. The long live result is one run and awaits controlled repetition. A point-transition trace measured approximately 115 ms in topspin serve preparation on two slow frames. The attempted single-bake initialization changed arm poses and launch position and was discarded. Serve preparation remains open. Match serve drivers now share the court ball mesh, and CPU servers skip constructing the hidden aim guide. All 32 launch comparisons across the four serve styles matched exactly. The human guide remained available in the native check.

Local captures, timing CSVs, and logs are in `work/live-graphics`. An isolated Windows desktop is available for GPU checks while the user is playing. Keep the user's monitor placement and settings intact.

## Acceptance criteria

### Frame delivery

- [ ] Treat 16.67 ms as the working budget. At the reference settings, target p95 GPU rendering at or below 13.5 ms and p95 CPU game and render submission at or below 12 ms when measured on the critical path. CPU and GPU overlap. Report them separately.
- [ ] For warmed, capped 60 Hz live play, target p95 wall frame intervals at or below 17.2 ms, p99 at or below 18 ms, and no frame above 33.3 ms in each reference run. Record both the number above 20 ms and the actual frame-time histogram. The tolerance accounts for timer and presentation jitter around 16.67 ms.
- [ ] Capture first-frame time, input-ready time, and first-rally stalls separately. Use a provisional goal of input ready within 5 seconds on the reference PC after a warm relaunch. Record a cold load separately. Set cold and transition limits from measured baselines.
- [ ] Record peak private RAM, GPU memory where available, and memory growth during a 20-minute session spanning match, replay, and menu. Compare to the starting build before selecting absolute memory limits.
- [ ] Verify 60 Hz simulation behavior at steady display rates and under a forced render stall. A render-quality change must preserve contact outcomes, animation events, input windows, and replay order.
- [ ] Start with the current RTX 5050 Laptop reference machine. Capture actual window size, render scale, AA, driver, cap, VSync, power state where available, crowd, mode, focus, and recording state. Establish the lowest supported hardware tier from measured data before promising results there.

### Image and motion quality

- [ ] Compare identical saved poses with the normal camera at the same exposure, render size, and camera placement. Use a close-up separately to check face, hand, fabric, gear, and hair detail.
- [ ] Review native-speed footage for net and hair shimmer, ball ghosting, player silhouette, skating feet, pose snaps, clipped clothing, and washed-out team colors.
- [ ] Approve a small reference set of licensed sports footage or original captures for indoor, beach, and grass. Record the visual differences that matter at gameplay distance and use those to prioritize art production.
- [ ] Demonstrate a representative serve, pin approach, middle quick, double block, dig, and landing. For contact-critical motion, review front and side and pair pose evidence with the game event. Keep the authored clips and contact solver unless the measured defect requires changing them.
- [ ] Every accepted fix needs an observable result, a compatible fallback where the renderer needs one, and a documented performance cost. Keep unmeasured or renderer-specific work labeled accordingly.

## Work order and test matrix

### 1. Baseline and attribute the cost

- [ ] Run a deterministic live fixture and a saved-frame visual fixture. Fix roster, venue, camera, start state, and crowd. Keep dedicated run settings outside player saves. Log the simulation phase alongside each frame.
- [ ] Minimum baseline matrix: indoor 6v6 with 48 spectators and 96 spectators, a career hitting or defense drill, beach 2v2 and 4v4 clubs, and grass custom play. Use the normal match entry points and expected roster sizes.
- [ ] Use at least three warmed runs per gate. Include at least 60 seconds of live-ball time per run. Use shorter runs for debugging and label them as such.
- [ ] Pair recording enabled and disabled on the same machine and match. Keep editable replay enabled in both. Add a frozen replay sample to distinguish simulation and animation work from rendering. Keep capture for visual comparisons out of timing runs.
- [ ] Attribute outliers using CPU script and physics time, render submission, GPU time, draw calls, primitive count, recorder queue, actual GPU read path, and phase. Use a lightweight diagnostic at the source when a spike is missing attribution.
- [ ] Separate compilation and asset creation, CPU simulation, rendering, and I/O. Use a controlled A/B before optimizing any one subsystem. Keep raw CSV and commit identifiers with the conclusion.

### 2. Buy back predictable frame time

- [ ] If start-up dominates, instrument roster setup, hair and kit creation, court construction, shadow and reflection warm-up, and first draw. Separate duplicate resources from real compile and upload costs.
- [ ] If recorder cost is material, trace transfer dimensions, queue latency, resize and encode, fallback readbacks, and output writes. Keep report and montage clip semantics, 20 FPS AVI playback, and independent editable replay. Bound queued work and avoid triggering a second stall during recovery.
- [ ] If characters dominate, test one, four, and twelve visible skinned athletes while keeping simulation load fixed. Find expensive surfaces, shadow passes, transparent hair, duplicated meshes, and excessive shader updates. Use screen-size LOD and crowd cadence with stable silhouettes.
- [ ] If simulation dominates, profile per phase and split AI, ball queries, pose solving, and replay sampling. Keep contact ticks at their current cadence. Cache invariant work and reduce optional work only.
- [ ] If the GPU dominates, compare scaled resolution, AA, shadow passes, lighting, and post effects independently. Use low-impact reductions for distant crowd and scenery before touching the athlete, net, or ball.
- [ ] Tie new quality tiers to the measurements. Keep a stable Automatic default and saved overrides. Profile quality changes and tier transitions as well as steady state.

### 3. Build an indoor reference at live quality

- [ ] Set the visual target from actual 6v6 camera views. Expose athlete faces and silhouettes under both halves of the gym while keeping white lines and ball readable.
- [ ] Refine physically consistent material response for skin, hair, cloth, wood, masonry, metal, and the net. Compare against the same footage before adding more post-processing.
- [ ] Evaluate baked indirect lighting and static reflections against the existing directional lighting and probe setup. Import or author lightmap-ready meshes where justified. Preserve dynamic shadows for play.
- [ ] Improve heads, ears, hair fit, eye shapes, hands, and gear using licensed or project-owned assets. Define gameplay and close-up LODs. Verify the character sweep across skin tones, body builds, and common apparel.
- [ ] Give weight to the outside hitter plant, jump and landing, the block reach and press, and dig transitions. Track foot slip and contact alignment. Treat cloth, hair, and soft tissue as bounded secondary motion driven by live movement.
- [ ] Preserve functional gear fit, limb clearance, diagnostics, and score and timing readability. Review attire through play and replay.

### 4. Extend the validated systems outdoors

- [ ] Apply shared player, ball, and material improvements to real beach and grass modes. Benchmark their normal rosters, crowds, and cameras separately.
- [ ] Beach must show sand bounce light, shadows at feet, packed and loose texture, and readable net and ball. Prototype footprints and localized sand particles on actual ground events. Add geometric deformation only when the camera makes the improvement worth the cost.
- [ ] Grass must show turf scale, wear, and believable outdoor shadow. Test cleat contact, short grass shading, localized dirt, and distant foliage without moving the collision plane.
- [ ] Check bright sunlight and overcast conditions on each outdoor surface. Preserve exposure, ball readability, and material response when changing venues.

### 5. Release validation

- [ ] Verify capture and pause, editable replay, timing fades, clock and FPS HUD, stamina, reception hold meter, input, and Windows audio using the normal entry points where affected.
- [ ] Keep career progress, controller and audio settings, formations, drill setups, and saved highlights intact across development runs. Verify data migration when formats change.
- [ ] Validate normal, low, and high settings on supported desktop configurations. Keep fullscreen and per-monitor handling explicit in any visible QA launcher.
- [ ] Repeat full-match and long-session gates with recording and replays enabled. Publish the measured FPS, visual artifacts, tested scope, known failures, and commit. Leave unmet gates open.

## Deferred presentation features

- [ ] Small trait icons beneath athletes at relevant moments. Evaluate heavy topspin servers, quick lateral blockers, high-contact hitters, and reliable passers. Derive icons from actual ratings or traits and protect ball and timing readability.
- [ ] Away-serve crowd pressure using actual crowd and crowd intensity. Investigate Confidence or composure as mitigation. Provide independent shake and controller vibration controls. Keep any simulation consequences out of the first presentation prototype.
