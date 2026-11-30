# Volleyball feature record

The following describes the intended full game. A menu route, stored rating or prototype does not establish that a feature is finished.

Use the game’s own court, athletes and equipment for menu art and loading screens. Use in-engine captures, licensed photography or artist-created assets. Avoid AI-generated imagery throughout the game. The home menu and loading screens share a highlight rotation that starts with a spike, a stuff block, a jump spin serve and a dig. Settings > Clips lets players preview, include or exclude each clip, import personal videos, or leave the rotation empty. Each shot uses actual gameplay sampled at 120 frames per second and played at 30. Still frames from the spike cover the start of playback.

Planned replay feature: from a replay, mark the start and end of a great play and save it to a personal highlight library. The player can include saved clips in the menu rotation or take them out again.

## Indoor practice baseline

Click the shared top-left clock to copy its displayed timestamp, including tenths of a second. In a match, Report replay queues the current replay position or the most recent live play for the chat relay.

The shared indoor court is 10 metres wide and 18 metres long. The centerline and attack lines retain their depth. Antennas, painted sidelines, floor contact, in/out calls, and formation maps use the same width. Indoor sixes prioritize 60 FPS. The gym uses its reflection probe in live sixes, and video capture can sample fewer images under load while keeping the AVI timeline at 20 FPS. Editable replay remains separate from video capture.

Dig from Five shares the Serve and Receive camera: 52-degree field of view, pivot (0, 1.5, -4.4), and arm length 0.48 times the saved distance plus 2 metres, with the same orbit, elevation and gym obstruction check. Middle-button drag orbits the live digging camera for the current visit. Reopening the drill restores this opening view. The coach feeds a far-side setter for a zone-four attack against one pin blocker; the near-side defender starts in five.

The studio places the receiver in a two-meter ready square in the indoor gym and previews serves across three widths, three heights and three depths around each of the three defenders. The top edge stays 2.20 meters above the grid base. Existing bottom and upper assignments carry into the bottom and top rows. In Dig from Five, holding A prepares the mapped movement for the projected contact and releasing A times the dig. Dives are separate full-body actions.

For a two-arm forearm reception, dig, or bump set, establish one platform before the footwork develops. The shoulders reach together, the elbows extend toward the ball, and the hands stay clasped as the elbows absorb impact. The rendered pose and replay must preserve that same platform through the lunge. Overhead hand sets use their own hand shape.

In serve-and-defend rallies the server can move into defense after recovering from the serve. A pin blocker who cannot close in time peels into short defense, shuffling while facing the ball and attempting digs alongside the server.

A committed spike carries its selected shot pace and timing through contact. Reuse the authored Attack Camp approach and swing for match attacks. Adjust playback cadence to fit the approach and contact window. Mirror the right-handed animation for left-handed players. Sweep the posed hand against the ball. On every spike, the hitter opens the hitting shoulder in the draw, then turns the hips, legs and chest toward the outgoing shot through contact and follow-through. Aiming changes direction, and the ball can hit the net or land out.

CPU hitters recover off the net with a forward-facing shuffle toward the three-metre line before their next approach.

During live play, coaches and athletes track the active ball with bounded head yaw and pitch. Tracking eases off during fast chases and when the ball passes behind them.

A new indoor drill starts with practice already happening in a staffed gym. Inherit `scenes/indoor_practice.tscn` and extend `scripts/indoor_practice.gd`. The career setter tryout uses this entry point. Older standalone drill scenes predate it and require migration when revised.

| Carry into the next drill | Shared implementation and behavior |
| --- | --- |
| Gym and people | Rooted hair strands respond to head motion and air movement. Court shoes vary in collar height and upper construction. Oversized practice jerseys hang over the shorts, with longer sleeves and loose hems. Shorts, jersey hems and cuffs ripple with movement and settle at rest. Keep the court, flexible net, posts, seated teammates, bleachers, scoreboard, lighting and camera collision. Use the player profile, numbered practice jerseys, varied bodies and equipment, and the coach’s separate outfit. See `tryout_gym.gd`, `practice_kit.gd`, `bleacher_seat.gd` and `gym_physics.gd`. |
| Practice in progress | `tryout_rotation.gd` owns the coach’s supply, issued balls, loose balls, pickups, deposits and cart exchanges. Coach and crew use the same distance-driven walking pose with both hands on the cart. The coach turns the cart toward each station before pushing forward. CPU setters and demonstrations use neutral tempo. The athlete starts neutral and can select another tempo. The one-time net guide introduces seven spots and three arcs. Acknowledge it with the Xbox confirm glyph. All three rounds feed the active forehead with no horizontal chase. The crew stops moving when standings appear. Three setters each take 10, 32 and 72 at zones 1, 6 and 5. Rank their nine sets by targets made, then cumulative target error (unreleased balls count as ten metres), then roster order for an exact tie. The top-center score strip tracks makes and attempts for all three setters. Each scored attempt gives color feedback and a brief sound through the master volume. The results name the starter, backup and cut and offer restart or continue. Six crew members work in pairs. Human players can shag, move and set between turns. A stationary outgoing setter clears the next setter’s spot even after manually jumping or collecting a ball. Credit Team Chemistry on completed human returns. |
| Crew decisions | When supplies run low, roaming crew can take a ball from the off-turn setter and replenish the coach directly.  Reserve a reachable ball, approach from outside, yield to the feed, pick up, carry, deposit and return to station. Leave balls under the stands. When losses reduce usable inventory below ten, stage a replacement at a sideline cart for the crew. Final body turns have speed and acceleration limits. A final skeleton modifier bounds torso, neck and limb rotations and their per-frame changes across clip and procedural transitions. Walking without progress for one second triggers recovery around obstacles and people. Preserve physical contacts during recovery. |
| Xbox controls | Use `xbox_controls.gd` for bindings and button images. LT squares up, RT sprints, and LT + RT gives a faster shuffle. With LT held, X calls the 10, Y the 32 and B the 72 back set. Hold Xbox A to load a jump and release it to take off. LS click toggles the trajectory. Right-stick up/down selects high/fast tempo and either horizontal direction selects normal. The selection persists across sets and CPU turns. Moving the stick previews the arc before a target button is held. The active setter has a gold surname on the existing stamina ring. |
| Ball contact and feedback | Hold to prepare, release at the hands. Incoming flight and physical hand contact govern timing. A valid hand release sends the set even when the standing or jumping technique misses the rep objective. Keep skill-based timing windows, the floor ring, surname, stamina, jump and set cues, and the target glyph. Focus turns through the shortest angle, brakes at the selected stance and holds that heading. At release, facing the set reduces placement scatter for human and CPU setters. Back sets use a net-facing stance and a wider angular tolerance. CPU setters use focused footwork while moving to a set. On stationary reps the coach aims above the active setter’s forehead at their own height. Human and CPU setters can rotate and jump with their feet planted horizontally. |
| Review | Pause offers Reset drill to restart the session at rep one with fresh carts and crews. Career rewards already earned stay credited. Preserve input and interaction traces, the top-left local clock and color-coded FPS on every visible screen (including menus, loading, pause, scripted launches and replay), and rolling recordings. Indoor 6v6 match scenes upscale their 3D view from 80% resolution and omit volumetric fog. The HUD renders at window resolution. Watch a rep at gameplay distance. Check both pins, feet, hands, clothing and contact through movement. |

For a new exercise, change its objective, feed, targets, scoring and progression in the derived controller. The shared scene supplies working setting reps by default. Override `start_drill()` for entry and `save_scorecard()` for drill-specific progress. Keep career checkpoints in the career controller. Verify a new exercise through its menu entry, including a short athlete, an unattended toss, a remapped controller prompt and a loose-ball return during another setter’s turn.

## Competition and progression
Home offers My Career, Play, Create Player, Settings and Quit. The prototype training catalog remains available to development scenes. My Career opens the Falcons high-school tryout story with athlete creation, a layered wardrobe and a 100 Volleyball Point budget shared by gear and ratings. Individual saves retain jersey number, appearance, balance, perks and progress. Career offers the setter target evaluation and a five-attack defense evaluation in zone five. Offline match setup supports independent teams of 2–6. The controller can join Home or Away or stay in the middle to watch both CPU teams. The court opens full-screen with two referees, two line judges and a whistle before service. Online stays disabled. Select both squads with full-body athlete cards, overall, offense and defense ratings. Choose the kits, match ball, gym, grass park or stadium, spectator count and points to win (7, 11, 15, 21 or 25, win by two). The 2v2 career progresses through tournament arcs with dialogue explaining opponents’ philosophies. Opponents specialize in blocking, attacking, defense, serving, all-round play, deceptive jump sets and setter dumps, cut shots, roll shots, line attacks, high hands, and early one- or two-contact returns. Start with a small salary. Tournament winnings buy skills, haircuts, footwear, branded garments and accessories.

## Rules and techniques
Short court confines both teams to the three-meter zones and allows normal attacks, back sets and jump sets. Volleys begins with an underhand serve and requires one touch over the net. Singles plays like tennis. Team volleys rotates entrants through the back and eliminates the responsible player on a floor ball or error, down to uneven sides such as 1v6. Support short-court volleys. Arcade supports 1v1 through 10v10 with slow time, fire, ice, stun, super jumps, teleportation and lightning.

Future camera feature: optional ball-follow in the swing preview to watch the landing and rebound.

Planned camera option: play from the controlled athlete’s first-person perspective.

Future arcade spike challenges include two power shots:

- Roof the ball. Spike the ball into the opposite court and bounce it high enough to hit the gym ceiling.
- Bounce it back. Spike the ball into the opposite court, bounce it off the gym wall, and have the wall rebound carry it back over the net to the hitter's side without another touch.

All players have individual forearm and hand ratings for each of reception, setting and defense. Dives and lunges use the relevant rating. Height spans 5–7 feet, vertical 10–60 inches. Include wingspan, block, speed, stamina and separate ratings for underhand, standing float, jump float, spin, spin-to-float hybrid, float-to-spin hybrid and sky ball. Hold to prepare, reducing mobility. Release at the contact hitbox. Mouse wheel and controller adjust angles. Timing, force, incoming pace, wetness and skill control the vertical and horizontal error cone, including backward errors. Absorb hard contact with elbow give. High arcs enable sky balls; powerful serves have narrower timing and fast descents.

Support cross, line, high hands and stuff blocks. CPU pairs in 3v3 and triples in 6v6 share one block takeoff instant. Include swing, squat and deep beach blocks and long-approach and squat attacks. Include dolphin, pokey, fist, punch, double pokey, spike, jump set, two-ball pokey, back-bump dump, hand-set dump and back-set dump. Dig with either arm, both arms, hands, center platform, chest, head and pancake. Use distinct reach, contact and recovery animations.

## Presentation and venues
Target realistic, high-detail player models, clothing, officials and stadiums. Indoor, outdoor hard court, grass and beach sand support varied venues and short court. Grass throws dirt from running feet and ball impacts. Add ground-specific sounds, distinct ball and block contact, high-speed wind trails and impact rumble. Momentum modestly improves skill, power and jump. Hands on knees before serve, transition into reception, high-five after rallies and vary team celebrations.

Advance from quiet facilities to public courts with sparse spectators and optional refs, championships with first and second referees, major championships with line judges, large stands, Olympic-scale stadiums and domes. Rain makes contacts slippery; wind affects flight and moves trees and national flags.

Crowds split allegiance, hush before serves, chant, jump, wave, celebrate, argue, fetch food, hold flyers, throw streamers, wear coordinated shirt patterns and display player-name signs and big-head cutouts. Include rhythmic clapping, fans following long sky balls together, and delayed away-section reactions. Announcers react to score swings, tactical tendencies, substitutions where applicable and individual plays. Allow crowd, commentary and presentation effects to be toggled separately.

## Wardrobe
Support forward, backward and sideways strapback, snapback and fitted caps; sunglasses in multiple shapes; hoodies up/down, tees, tanks, shirtless, long sleeves and compression layers; varied shorts lengths, patterns and colors; pants, compression bottoms, bikinis, sand socks, shoes, leg/arm/calf sleeves, sock lengths, gloves, headbands, masks and haircuts. Layer masks, hoods and headbands. Generate coordinated CPU looks, including optional capes, armor and exotic effects.

Each high-school setter takes nine consecutive attempts. Jordan opens, the career athlete goes second, and Micah finishes. Hold A during Jordan's turn to skip his remaining attempts. The handoff fades through black. School players have a saved studio headshot, age, hometown and handedness. Final standings use green, yellow and red in rank order. The setter tryout starts with high sets. RS down or sideways selects medium, and RS up selects high. D-pad up toggles 35% speed. Coach dialogue appears briefly above the speaker. The top score strip pairs circular player portraits with names, made attempts and final placements. During a teammate’s turn the score strip stays visible. Carts block player movement, including while being pushed. After scoring, the crew collects reachable balls and joins the setters and coach for a center-court huddle.

Desktop uses Forward+ with high-resolution shadows. Practice target cords are anchored at the rim and transmit localized impact through neighboring knots. Clothing responds to changes in movement, and the seated team tracks the current ball. Test the full scored rotation as well as off-center rim impacts when changing simulation or presentation.

Leave room for the last player to enter the huddle, then close the circle together. Use the nearer shoulder or back panel when teammates differ in height. Frame the debrief from player height. Huddle contact comes from behind each teammate: high arms wrap the shoulders, low arms reach around the waistband. Inspect both from the rear. The indoor tryout uses 1.35� linear render scale and 8� MSAA.

Huddle hands open at contact. High palms rest face down on the neighboring shoulder; low palms face into the rear waistband. Training jerseys accumulate localized dampness from distance covered and stamina spent, then dry gradually at rest. Rebuild the shorts and reference skin weights with tools/bake_practice_garments.gd, then fit the sourced tee using tools/fit_training_tee.gd. The player jersey supplies the huddle contact surface. Check the cuff, shoulder, and printed number with arms both raised and lowered.

The four practice carts each have four rolling casters. Balls are stored in cart-local slots and follow the frame when it turns. A loose ball that settles inside an open cart joins its inventory.

## Game notes

When a request begins with “game notes,” record the idea here for future consideration. Implementation waits for a separate request.

- **Future scenario simulations.** Recreate individual rally situations with a specified rotation, controlled player, ball and starting positions. Start with P1 in setter-three receiving a libero pass, releasing from the net, and calling for the second ball.
- **Adding a replay to the montage.** Preserve the source rally, then enter replay mode, frame the relevant action and capture a cinematic cut in the existing montage style. For a block-out, show the approach, hand contact, deflection and landing. Review the cut before adding it.

- **Uneven matchups.** Let each side choose its own team size. Examples include 2v3, 2v4, and 1v6. One possible variation has one side playing one-contact volleys while the other plays regular volleyball.

- **Licensed teams and athletes.** Explore partnerships with leagues, universities and schools for participating teams and athlete likenesses, rosters, statistics, ratings and rankings. Track which teams, athletes and seasons each agreement covers.
- **Conditioning after a poor performance.** A future shuttle-run drill could use timed button presses to race teammates. One possible consequence for finishing last is reduced playing time.

- **Unlockable block reactions.** A stuff block (“pack”) could trigger an exaggerated, optional reaction from the blocked attacker, such as snapping their head back in surprise. Special reaction animations could be earned through play.
- **Learn from opponents.** Face a specialist and see their signature skill in a match. Beating them could unlock a chance to train with them afterward and learn the skill they used.
- **Linked beach and indoor careers.** Carry learned skills between both campaigns. Beach opponents could teach pokeys, dolphins, and cutties, while indoor specialists teach their own exclusive skills. A player could bring a beach technique back indoors or return to the beach with something learned in the gym.
  The progression goal is one athlete with a growing repertoire. Each form of volleyball should offer that athlete a reason to play it.

Indoor practice counts descending rim rebounds that enter the called basket. Early release has 65 ms of additional grace while the ball reaches the hands. Timing percentages are measured against the setter's timing window. Collectors turn and accelerate into new paths, and huddle neighbors can reopen a gap for a late arrival. Gameplay pause opens on Resume, with Options, Restart and Quit below.

## Future setter moves

Setters should be able to tip-set to a teammate with either hand, or send the second ball over the net with a left- or right-handed dump. A jumping setter can choose a soft tip dump or a hard, spike-like attack dump. A full spike approach should also support either a set to a teammate or a hit over the net.

The movement system needs to distinguish a straight-up jump from an approach jump while preserving the choice of what to do with the ball in the air. How players signal the jump type, hand and contact is an open control-design question.

Two designated collectors retrieve loose balls after the coach finishes the tryout throws. The active setter can tap a loose ball away from their feet. In the developer console, vison and visoff show and hide current commands over the team. A cut career athlete must restart the tryout. The school captain wears a bar below the number on both jersey panels.

## Future referee challenges

Occasionally a referee should make an incorrect call. Teams should be able to challenge the call and have the decision upheld or overturned after review. The challenge system is a future feature. The review should use the rally replay, including the sequence of ball, block and floor contacts. Challenge limits, eligible calls and controls are open design decisions.

The tilde console lists career and diagnostic commands. In indoor practice, replay pauses the drill and exposes recent poses with a scrubber and independent inspection camera. The gym court surface and player floor clearance follow the raised maple deck.

The practice coach wears a whistle and signals the start and finish before handling another ball. Rival setters aim for two to four makes per nine attempts, including skipped attempts.

Feeding resumes at the active setter and station. Coaches can feed from either side or the handle of a cart. A missed jump-set toss continues to forehead height. The whistle cue is shared for future officials. Huddles use idle legs and can clear movable carts and target stands. Practice footwear includes low, mid and high collars, varied upper panels, sock colors and heights, and full or three-quarter tights.

Indoor hand sets preserve the physical button-release time while a prepared setter waits for the descending ball to enter reach. A 65 ms on-time band and a short hand cushion accommodate releases around visible contact. Jump technique is graded separately.

Training Camp / Setting / Set to Target runs on the same indoor practice controller as the career tryout. Solo practice recycles issued balls after each result and repeats standing and jump sets without roster rotation. Play and Training Camp use the indoor gym and shared athlete kit for match-based drills.

Gameplay prompts default to mapped Xbox glyphs regardless of connected devices or recent key presses. Keyboard prompt text requires an explicit opt-in in Controls.

Solo Set to Target starts with the CPU demonstrating on the active athlete. Xbox View switches to player control and back. When ownership changes during a toss, the coach feeds a fresh ball for that setter.

Keep Xbox prompt textures resident across redraws so CPU and player prompts render the same mapped button.

CPU setters choose a takeoff lead and release offset per toss. In solo camp a centered release aims at the target center, while early and late releases change set depth.

Solo setting camp samples tosses across a one-metre disk around the setting spot. The player moves with the left stick and the CPU shuffles under the feed. Lateral placement is independent of toss height.

A CPU preparing second contact holds focus and turns its shoulders toward its own zone four. This applies to standing, jump and forearm sets, including a libero taking second ball. A set to two travels behind that stance. Turns have a per-frame limit and can finish through the release on a late pass.

During setting practice LT tracks the live incoming ball. Holding a target button with LT turns the setter toward the appropriate set heading. CPU setters keep zone four as their focus heading across all set calls. Turning away increases placement spread while leaving over-the-shoulder sets available.

Grounded pivots alternate support feet, lift the swinging shoe, and settle into idle. Airborne yaw follows the jump pose. Front and middle sets budget enough turning time to square by release; back sets begin slightly later.

Solo CPU camp can be used to inspect reception: the setter stays grounded, moves the forehead under the incoming ball, faces the called set heading and holds the two-handed setting shape for 1.5 seconds before the next toss. View restores playable sets.

The shared natural ready stance raises the torso by 20 degrees while retaining its knee bend and foot placement.
Grounded turns use longer alternating steps and keep the feet planted through small heading adjustments.
Setters raise their hands during the hold and finish shaping them as the toss descends. Offline match setup remembers the selected ball brand and displays its panel colors on court.
Grounded square-ups use a short right plant and a longer left swing. The hips finish turning with the left foot.
In Setting Camp the CPU runs toward higher backcourt tosses and finishes each approach with one right-left plant. The hands rise within roughly a meter of the forehead. Pause Options can open Animation Frames on the recorded setter rep; saved copies retain the selected frame.
The setter pivots on the ball of the right foot as the hips square up. The left foot lands to give a stance slightly wider than the athlete's neutral ready stance.
Setting Camp targets position four on every rep, alternating standing and jump sets. The coach can feed both sidelines and deep zone six, within sprint range on clear floor.
Camp jump reps alternate vertical and moving takeoffs. Moving jump sets carry the approach velocity to the projected contact; sprinting is optional.
On a set the ball stays in the hands through a short yield to the forehead and a full arm extension. Flight starts at the fingertips.
Approach pace selects walk, compact jog, run, or sprint clips. Setting hands rise earlier with spread fingers and close thumbs; the outward push is quicker than the cushion. Strength governs horizontal set range from 5 to 13 meters.
On the lift to receive the set, elbows travel near the torso and stay near a right angle while straight wrists pass the face. The elbows open on the outward send.
The reference setting lift leads with open hands past the chest and face while the elbows trail underneath. The receiving pocket sits forward of the forehead, yields back, and drives up and forward.
Setting Camp exposes Edit set frames directly from Pause and opens on the recorded contact. The 105 ms cushion leads into a 40 ms outward push.
In Animation Frames, holding a rotation arrow repeats at five degrees per increment; single clicks adjust one tenth of a degree.
Setters keep a fixed open-hand pose, use the saved elbow lift during preparation and intercept the ball in front of the forehead. Standing setters load the knees and extend on the push. Saving a frame copy returns to the originating drill scene.
Setting fingers stay broadly fanned on the lift and descent. Wrists stay back through the 50 ms cushion and 25 ms push, then roll forward only in free flight.
Each athlete's current stamina percentage scales skill effectiveness linearly. Stamina spending and recovery use the same athlete-owned meter; endurance changes the cost of exertion.
Forward sets hold the wrists flat for 120 ms after easing out of the loaded grip before the wrists turn toward the target.
Camp pause sliders tune the active setter for this session and show current medium/high set ranges. Fingers open on the gather from the relaxed running gait.
RB cycles set heights. The incoming toss shows its projected flight and floor landing ring. Holding the set input begins opening the hands.
On descending tosses an active setter can lean and reach to either side. Contact follows the swept ball and the actual palm pocket, including on off-center releases.

Setting camp feeds cluster around the home between zones 2 and 3. Inside the attack line the setter can also call middle. The coach prepares the next toss during flight. Planted sets load the knees according to distance and available strength. Airborne contact has 77% of planted horizontal range.
Consecutive setting-camp tosses differ by at least one meter on each court axis. The practice HUD separates player identity, stamina, action expenditure, vertical jump charge and sport timing.
Incoming tosses use a small dark landing dot with a light edge. The outgoing arc is opt-in with left-stick click. Jump charge holds through flight and for 0.85 seconds after landing, then fades over 0.30 seconds and the setting timing arc appears during preparation and release in both CPU and player control.
Exertion also accrues slow-recovering fatigue. Endurance scales recovery between reps. The stamina bar communicates skill deterioration without a separate skill rating. Restarting the drill restores a fresh athlete.
Hold LB with a setting target to time an automatic jump to the descending toss. LT controls alignment independently. The timing arc uses the same on-time tolerance as release feedback and retains the original grade for buffered input.
For a playable off-center toss, the setter leans through the spine and extends both arms as the ball descends. Hand contact still determines the set.
The set cursor travels at one speed from the in-flight press through release. The green timing band reflects the contact tolerance at that speed. Perfect sets have a shorter outward push.
A setter already inside the coach or cart clearance margin can receive a toss along a route that exits the margin without moving closer.
Setting camp supports B back sets in addition to outside and eligible middle sets. Gray falls outside playable contact, orange is early, green is on time, and red is late. Playable early or late releases reduce placement accuracy.
Energy capacity is 25 plus five points per Stamina rating. Endurance sets rested recovery at 1-10 energy per second. Willpower allows one point of negative balance per rating point. Debt recovers at half rate and permits reduced skill until the reserve is depleted.
Back sets extend the arms together above the shoulders, following the spine as the torso arches farther for longer sets.
Back-set contact cups the ball with upward palms. The wrists extend into a palms-up finish and the shared follow-through tracks the outgoing arc tangent within overhead shoulder reach.
During back-set extension the chest, neck and chin lift together toward the outgoing set, easing down through recovery.
Back-set wrists keep the receive grip through ball departure and extend over the next 95 ms. Chest and chin arch progressively from the catch through follow-through over 180 ms.
The normal set pocket sits 7.5 cm forward of the head joint. Both grounded footwork and jump interception use this same forehead offset.
LT movement uses a continuous directional shuffle cycle with low alternating foot lifts, blended acceleration and a decelerating plant into contact. Stationary turn steps yield while shuffling.
Accepted manual set releases carry the descending toss into the moving palm pocket at the scheduled contact time. The incoming path still checks court and equipment collisions first.
Airborne setters transfer 22 percent of horizontal takeoff/carry velocity at contact to the set. Hand setting compensates for drift within available arm strength. Moving away from the target reduces maximum reach even for experts.
All three timing bands appear on target press, including before the toss and while moving into range. Physical reach is evaluated separately at release.
In player-controlled Setting Camp, hold the right stick to aim along the net between the two pins, then return it to center to time a bump set against the visible release meter. The authored forearm reception platform clip supplies preparation, contact and follow-through. RB selects height. Face buttons supersede the bump selection.
Andre Foreman's Volleyball uses a rotating home ball and keeps its original save directory. The animation menu opens the shared Setting Camp. Bump sets use directional reception reaches and low-save animations. Player equipment and shorts designs are selected in the creator and preserved in the profile.

Forearm sets preserve the approach shuffle, use reception footwork and low saves to intercept the toss, then carry the planted reach into a directional follow-through. Forearm placement varies with effective skill and fatigue.
Grounded forearm reception uses authored forward and lateral plant presets. Target steering affects the spine and arms. The frame editor preserves recorded body motion by default.
In Setting Camp, clicking the right stick while watching the CPU switches between overhead and forearm sets. View returns control to the player.
Back bump sets open the hips toward the hitting pin and carry the joined forearms upward through release. The planted feet anchor the turn.
On close bump sets, the setter steps into the incoming ball, plants before contact, and lets the elbows bend through the swing, especially on back bumps.
Grounded bump sets load the knees before contact and extend through the arm swing. Longer sets use a deeper load.
On grounded bump sets, the torso hinges forward with the knee bend and starts rising before contact. The back bump carries that rise into the overhead follow-through.
Grounded forearm sets use both the intended distance and arc height to scale the knee load and platform swing. The hands retain the reception grip through follow-through.
Grounded bump setters track the descending ball through a range of forearm heights. A low contact adds torso lean and wrist tilt. The back-bump follow-through runs at 75 percent speed.
The bump timing arc dedicates most of its width to playable releases. Follow-through starts from the actual forearm contact pose and uses a single directional swing.
Setting Camp Sliders allow natural, early, on-time and late CPU releases. An accepted early forearm release prepares the high intercept before the ball reaches the usual waist-height contact.
While watching the CPU in Setting Camp, left-stick click cycles release timing and right-stick click switches between hand and bump sets. CPU targets are drawn automatically from the eligible pins and middle.
During forearm preparation the platform aims at the anticipated intercept. A high descending toss does not pull the arms up and back down before the strike.
Player-controlled bump sets allow up to 23 cm of collision-checked assistance toward a nearby ball. A buffered release uses the last verified descending forearm overlap so a fast ball cannot invalidate good contact before the input is processed.
Missed sets land and roll for half a second before the next attempt. Switching target buttons during preparation starts a fresh meter, with a brief allowance for the thumb to move between buttons.
Players can change between any available set targets during preparation. Near contact, the reach check also accounts for the ball and head moving past each other within torso-lean range.
Light analog input eases into walking, with cadence matched to movement speed. The walk cycle owns its footfalls through slow turns and continues across player-controlled camp feeds.
Training Camp > Attacking > Approach and Spike uses the Setting Camp coach feed and CPU hand-set mechanics. The CPU hitter waits for the set, takes a three-step approach with a backswing, and jumps forward to spike. View toggles player control. Left stick moves, LB starts the approach, and X times the swing.

## Next session agenda

- Attack variations: cut shots, roll shots, tips, pokies, fists and dolphins. Check left- and right-handed hitters throughout.
- Setter dumps, faking an attack approach into a set, and two balls.
- Blocking, defense, digging and serving.
- Celebrations, high-fives, crowd animation and spectators in the stands.
- Review the out-of-bounds hit and how the net reacts at gameplay camera distance.

The attacking demo refreshes its feed setter's stamina each rep and the hitter shuffles into position. Shared net impacts compress the cloth and tape, then recoil around the impact point.
Every playable drill carries the active athletes' stamina and jump indicators, including CPU demonstrations. New drills inherit these readouts alongside shared practice mechanics.

Shared approach and setting jumps scale vertical reach with stamina at the start of the jump. Attack practice exposes the feed set's arc in Sliders.

In attacker control, hold X for court left, Y for middle, or B for court right from either pin. The hitter tracks the set and leads toward its intercept with the left foot. Release at contact for power. Early timing biases depth long and late timing drives the shot down.

Attacks allow 30 cm from palm to ball center during the strike window. A small upper-body reach assists close swings and eases away through the follow-through.

Player-controlled ground movement uses shared LT lock-on and RT sprint bindings. LT keeps the athlete facing the ball as the stick steers a grounded shuffle. LT and RT together accelerate that shuffle and consume stamina.

Once an automatic attack approach starts, the face button selects shot width and the left stick adjusts depth and trims width by up to one metre either side of the lane on the opponent's court until release. Every manual shot starts 4.5 metres beyond the net. Effective Spike placement controls target speed and scatter radius. Release timing can push the shot beyond the indicated area.

The attack landing marker previews the aimed ball flight: green in, yellow tape-over, red net, orange out. Depth extends ten feet beyond the baseline.

Short attack plants use the authored front arm-lift curve. The attack release meter grades releases from 85 ms early through 270 ms late as Perfect; release labels are Early, Perfect and Late.

Shared cloth and tape rebounds retain 20% of incoming speed at release. Spike launch pace depends on forward approach momentum and fatigue-adjusted jump height, including short plants at the net.

Attack timing also considers approach arrival. A playable button release can grade Late when the plant starts behind schedule or the palm first reaches the descending set late. Net contact alone does not determine the timing grade.

Attackers use their full stamina-adjusted vertical. Farther sets speed up the run-up and plant in proportion to effective Speed. The hitter must cover the ground before starting the plant.

Spike feedback centers its timing bands 305 ms earlier, checks release against palm arrival and plant timing, and confirms Perfect only after clean net clearance. Grading never redirects the launch. All spikes can rebound from the floor.

## Future court and multiball modes

- Nine-man volleyball with its own rules and court dimensions.
- Larger configurable courts, including 10 m and 15 m size options. Exact layouts are open.
- Multiple live balls at once. In Swedish two-ball, one player on each side serves simultaneously across the net to start two rallies. Scoring and restart rules are open.

## Future player chemistry

Track chemistry between teammates. Higher setter-hitter chemistry improves anticipation of set location and tempo so the hitter more consistently times the approach and takeoff.

## Future training camp drills

- Blocking test: run single, double, and triple blocks against live sets to each front-row position.

- Touch Ten
- Butterfly defense
- Drills off the box
- Transition drills
- Hitting lines
- Bounce-offs

Practice observation notes can capture each drill's starting positions, ball feeds, player rotations, and reset or scoring rules.

The practice replay legend uses Xbox glyphs for sticks, bumpers, triggers, face buttons, D-pad and View. Keyboard hints follow the Controls preference.

Blocking practice fields four available hitters. Each feed independently chooses a left pin, 51, pipe or right pin attack. During recovery, each hitter advances the grounded animation before applying shuffle footwork. The loading-screen rotation includes 4,980 historical facts derived from the Olympic athlete-events dataset through 2016 (https://github.com/rgriff23/Olympic_history).

The replay arm overlay shows all six blocking arms on every frame. Blue shows the recorded arm pose and green shows capsules eligible for block contact.

In blocking practice, all four attackers run their own approach lanes as the pass reaches Bell. On set release, the three unselected hitters brake into position-specific cover, then recover for the next feed.

The CPU middle can commit to a nearby quick runner accelerating toward Bell before release. This read uses the visible approach and can leave the middle airborne against a pipe or pin set. Each rep logs the released route and endpoint.

The pipe covers deep in six, the far pin shades inward from its own lane, and nearby front-row hitters cover shorter. The middle runs a 50 or 30 at tempo zero every feed, including decoy jumps. The pipe uses tempo 1. Pins use 0, 1 and 2. Tempo 3 is reserved for out-of-system play.

Random-height blocking feeds assign a separate tempo to every route. Each runner times the approach to that call. Uncommitted blockers observe the released ball before estimating its lateral destination. After a block-out at the pin, the CPU block shares the read for that hitter and lane. The outside blocker shades toward the antenna and turns the palms inward sooner. The middle seals the inside seam. In the lab, Escape or Start pauses or resumes the live rally. The pause panel opens Replay at the paused frame. Leaving replay returns to the pause panel. Reset starts a new feed with both teams at full stamina. Automatic repeats carry fatigue forward.

## Future blocker scouting

Track set distribution by opponent rotation, eligible hitter and tempo. A CPU middle can combine those tendencies with a read of the live approach to shade a lane or take a first step before release. A small sample should carry little weight, and a setter running against tendency can wrong-foot the block.

All blocking-drill hitters transition from running into the shared attack swing. Blocker bumper inputs do not select the CPU shot type.

Random height defaults on for blocking. The controlled blocker can move from coach release. Replay Slow-mo cycles half, quarter, eighth and sixteenth speed.

After the dead-ball reset, the ready whistle gives 509 full lateral and depth control until the rally ends. CPU close and peel assignments only steer computer-controlled blockers.

The attack aim selector offers random court placement, targeting the block and avoiding the block. Near the tape, LT squares the blocker to the net. Holding A prepares a swing block and the body completes the turn through takeoff while lateral lean and individual arm reaches remain available.
Attacking and blocking practice report which blocker and limb touched a spike. The middle can anticipate the quick after repeated scores or through a tactical order.
Training Camp Serving includes Serve and Receive, a baseline timing drill with three passers and reversible spin/float hybrid selection.

## Future curveball serve

Reserve the full-strength sidespin trajectory (1.15 m of lateral bend at mid-flight) for a future curveball serve. Ordinary D-pad sidespin uses 30% of that bend.

## Future setter perk

An exceptional setter can deliver faster offensive sets across the net width. Ordinary setters in the serving rally currently cap horizontal set speed at 23.4 km/h.

## Future spin serve toss options

For a spin serve, the server can toss with the left hand, the right hand, or both hands together.

## Reception backspin

Across drills and matches, a received ball should generally leave the receiver with backspin.

CPU receivers signal a leave by spreading both arms as the ball approaches.
The shared indoor gym has five additional meters of runoff on each side and behind each baseline. The stands and end-wall equipment move with the walls.
Reception Studio uses the same seated teammates and four-row sideline bleachers as indoor practice.

## Future feature - skill progression through play

Players level individual volleyball skills by using them. Simulated drills award XP to the skills practiced. Completing the same drill manually awards additional skill XP. This replaces allocating stat points for skill growth. XP rates and the manual bonus are to be tuned.
Track the best level achieved manually for each drill. A player can simulate that drill at any level they have earned, including the highest level after a perfect manual run. The simulated result earns the XP for that level, with the extra manual-play bonus reserved for playing it again.
Future feature: Players can get the crowd involved with chants such as Let's go, da da, let's go. Crowd involvement builds team momentum and boosts jump height, strength and willpower.
Training Camp / Serving / Reception Test uses the controller serving drill and the three draggable Reception Studio stances. The receivers pass to position 2.5 for a jump set and a hard attack from the left pin.

Future feature: Arcade volleyball with a mini-net.

Future feature: Ball doesn’t lie.

Future feature: Create several fictional athletic brands with distinct, original logos for shoes, apparel and equipment.
On incoming serves, check the flight segment up to the first gym surface for a reception before awarding the floor result.

The playable exhibition and My Career scrimmage use the same rally controller. The receiver may move before service and while preparing with A. Selection of a physical reception animation, early and late grading, serve spin and power, and block contact geometry are shared with their respective drills. Career setting and defense evaluations keep their drill objectives. A scrimmage uses the career athlete and leaves evaluation progress intact.

Offline roster cards show a player portrait, overall and natural position. The roster stops the highlight reel during selection. Career reuses its reception, setting, attacking, blocking, defense and serving lessons for controls practice. Practice leaves the story checkpoint intact. Five defensive feeds and two serves to each of three called zones lead to an indoor six-on-six scrimmage to five with assigned setters. Xbox A selects and B backs out of menus independently of gameplay bindings. Regular matches show serve spin choices at the baseline and tactical calls during play.

Career creation progresses through Athlete, Hair and face, Wardrobe and Attributes. New career athletes have an open position. Dress the athlete using body hotspots. A new athlete has 100 VP. Starting upgrade costs are 1 for charisma, 2 for standard skills, 3 for power, placement, stamina and endurance, 5 per quarter-inch of vertical, and 6 for speed. Every 15 upgrades in that attribute adds another copy of its starting cost. Unspent VP carries into career.

New careers open with four in-game highlights, then Coach Ellis welcomes the athlete to tryouts in the gym. Start practice pairs the athlete for pepper. Pepper scoring and drill inputs await design. Identity uses self-described heritage, independent complexion and an ISO country flag. National team selection and world championships are future features. The grass doubles, triples and fours, beach doubles and indoor sixes circuits track wins separately and advance from Local to Regional to Elite after each three wins. Career matches pay 12 VP per credited minute plus up to 6 for teammate grade and 3 for winning, with up to a 20% league bonus. A 100 VP start leaves about 12,350 VP to train an average unrestricted build. An 18 VP/min pace gives roughly 11.4 active hours. Perk XP accrues in proportion to skills mastered. At full mastery 812 minutes funds all four tiers in all 29 skills. Confirming prestige resets just one mastered skill to zero and raises its cap by two, up to five times.

First practice now teaches movement before pepper. Each opening drill runs a teammate demonstration until the athlete holds A for one second to enter the drill through a fade. Coach whistles at the handoff. Footwork starts on the left baseline: run to the net, shuffle right on the near side, backpedal, then shuffle left. Complete two laps. Baseline runners rotate to the tail after each demonstration lap. The queue watches the active athlete. Footwork demos draw one miss per five attempts and stationary pepper CPUs one per 25 attempts, with no adjacent misses per runner stream. Footwork errors vary by leg and distance. Coach Ellis draws from separate 500-line comedy decks for praise and correction. Jokes work across drills; only the appended coaching cue describes the action. Ellis reacts to about 75% of scored moments. Deadpan punctuation, emoticons and short internet jokes stand alone in compact bubbles. Longer sideline remarks occasionally get a gesture. Corners allow 0.85 seconds of moving-stick input to change gaits. Coach Ellis turns toward the runner and calls out missed cues or good reps in an overhead bubble. The team gathers for a reception demonstration before four pairs play across the width of the court. The controlled athlete carries the surname and stamina ring through both drills. Pepper feeds use the Serve and Receive studio grid, saved cell assignments, mirrored poses, leg overrides and mapped contact capsules. The demonstration receiver sits on the front bleacher after the handoff. Pepper grades a held reception on release and checks the live forearms against the incoming ball. The shared ring shows the timing. Returns rise above the platform by 2.35 to 3.05 metres. Coach feedback can be disabled in Audio options. An accurately timed CPU pass peaks at 6.5 metres and descends to the setter at two and a half. Reception skill widens the perfect timing window. Timing outside it varies placement and height. After pepper, the coach draws from a courtside ball cart and aims into a zone-five window centered 4.5 metres from the net, with the setter halfway between zones two and three. Focus on the far-side coach to trigger each feed within two metres, shuffle with the left stick, and time the platform release to pass to the near-side setter. Demo receivers rotate after five tosses. Once the human joins, misses do not rotate them out. Five successful receptions advance the career. Moving CPU passes require physical contact. The coach can correct a miss and reserves praise for a perfect five-ball turn. The setter plays the pass to position four. A left-pin collector deposits the set in a wheeled cart and exchanges it with the coach. Each career saves completed footwork and successful returns.

Shared court behavior applies across drills, career and tournaments. Active airborne balls show the common predicted floor landing ring until caught or grounded. Human and CPU receivers use the saved reception grid, hand and forearm contacts, and a continuous recovery to ready stance. Athletes jog between the court and the waiting line. Coach Ellis faces the active athlete, works from the referee stand area when observing, and moves to the cart when feeding. His shared reactions include gestures, head turns, pointing, comedic praise, and censored frustration. Honor the coach feedback option. Moving reception reserves praise for a completed perfect turn.
Back-row neutral homes for zones 5, 6 and 1 form a single line 2.2 m inside the baseline, with the outside passers 2.6 m either side of center. Use team-local homes on either side of the net before applying scouting, coverage or ball-tracking adjustments. Moving reception starts and resets at the zone-five home.

### Shared playable court baseline

Every new drill, career chapter, and match starts with the established left-stick movement, LT focus/shuffle, RT sprint, authored movement and contact animations, physical ball contacts, landing marker, and controlled athlete surname and stamina/timing ring. Use saved bindings and Xbox glyphs. CPU turn-taking, cart service and demonstrations run independently of human locomotion. During moving reception the human can move while waiting, entering, passing, recovering and leaving the rotation. Only CPU athletes automatically run back to their neutral spots. Pause and menu navigation suspend court input.

Xbox Menu (Start) opens the pause menu during every live career-opening drill and demonstration. Resume preserves the current rep. Restart starts that drill over. Save and leave records the active story node and credited reps; a partially played toss is replayed. Previously completed drills stay recorded when practicing one again. New chapters should use the same career checkpoint and shared pause menu.

The next career drill teaches setting at left, middle, then right. Complete two standing sets each to left, middle and right, then two jump sets each to left, middle and right. Demonstrate the current assignment before entry, teach the hold and release, and save each credited set.

Human reception, dig, attack, set and serve release feedback is shared across career drills, training and matches. Fade the result in and out at the top center with the signed millisecond offset and timing grade. Use the action-specific green and playable windows. Identify estimates and never invent a release time when no button was released.

Career hitting follows twelve setting makes. Attack a highlighted zone in 1, 6 and 5 from left, middle and right. Only a human spike landing in the called square earns credit. Serving and butterfly instruction follow in a future chapter.

Drill entry shows a clockwise progress ring around the bound button. The target button above the net stays static while the athlete times a set. A full entry hold fades directly from the demonstration to the human turn. Entering the career setting lesson from its demo starts a fresh human sequence at position four, standing, zero of two. In the career setting lesson the called target drives the floor halo, rim, binding and scoring until two correct sets using the called technique land.

Career hitting opens with a teammate attacking preset 2 sets while the career athlete waits at the sideline. Holding the entry button brings the career athlete in. Future feature: increasing Hand setting skill unlocks progressively faster set tempos.

Falcons team branding uses crimson and dark red with cream and gold crest details on the uniforms and home court.

Displayed vertical stays in profile inches. On-court jump displacement uses four thirds of the rated height before fatigue and jump loading.
When specifying an athlete's vertical in inches, use the stated number as the profile rating. For example, 42 inches means 42 on the stat sheet and a 56-inch full-strength on-court target. Apply the conversion once in gameplay.
Hard swing baseline in km/h is 20 + 0.75 times arm swing + 0.25 times strength. Both ratings retain 85 to 100 percent effectiveness according to current stamina. Spin serves use full baseline, with lower multipliers for other toss styles. Approach bonuses and contact geometry are separate.
In the attacking sequence, the hitter receives the coach toss, passes to the setter and attacks. The CPU cycles zones 1, 6 and 5. Attack and floor contacts sound; passes and sets are silent. Verify sound on the playable entry point with an output meter alongside visual review; a playing animation or a cue counter alone cannot verify audio output.
In the career hitting lesson the human watches from six during the demo. Reyes waits outside the sideline during the human turn. Only the CPU automatically returns to receive. The coach feeds the lane of the next attack for both roles while the human keeps free movement. Resolve the attack lesson first touch through the saved serve-receive grid, mapped motion, and swept contact capsules. The coach feeds from opposite middle and waits by the cart through the pass, set and attack.
During live play every airborne ball should show its predicted floor landing. At an in/out floor decision, highlight the landing half boundary green for in and red for out, using the same verdict as scoring. The prediction follows the ball until a touch or landing.
In populated tryout gyms, seated teammates converse in pairs and two background coaches gesture. Two pepper pairs use opposite runoffs clear of the attackers. They catch and wait when the live drill approaches.

### Universal contact timing feedback
Every timed reception, dig, set, attack and serve shows a brief top-center result that fades in and out, in every drill, career lesson and match. Show the quality (Perfect, Good or Bad) and the signed timing error in milliseconds with Early or Late when applicable. A missed contact still gets feedback, including a release before the ball reaches the hitbox or after it leaves. If the player never attempts the contact, show Missed without inventing a release time. Check early misses, late misses and successful contacts through the playable input path whenever adding a mode.
Future feature: expand the animation studio so community creators can author and share moves, including spikes. Let the team preview submissions on game athletes and select approved animations for actual gameplay.

Let players post requests in the animation studio for moves they want someone to create. For example, a player could ask, “Can someone make a swing block with a crossover step and a two-foot plant?” A creator could build it and submit the animation directly in response to that request.
CPU athletes stay square to the net and shuffle while assigned to block, including the read, close and return to base. The same facing applies when a human blocker focuses. Attack and dig assignments use their own movement. Blocking adds up to 10% of the athlete's vertical on a block, scaling linearly with effective Blocking. Holding the bound block button (Xbox A by default) trades lateral mobility for jump height in blocking camp and matches. A tap earns 60% of available vertical and a full crouch earns 100%. Across matches and drills, cap available block lift at chest height relative to the tape for each athlete. Skill and fatigue can give a lower jump. Reach tall on ascent, then press forward with the arms and fingertips across the tape at the peak on either side of the court.

Reception and dig contacts are silent, including overhead passes, CPU demonstrations and the career scrimmage. The defense lesson and digging camp sample the saved Reception Studio grid for the full body through contact and recovery. Live match CPU defenders commit to the dig animation once the pose starts, stay within the 2.25-radian-per-second final body turn cap and hold the follow-through before blending out. In matches with ball sounds enabled, the first floor impact is audible after any live flight, including a block deflection.

Career serving calls receiving zones 1, 5 and 6 in order. Each first landing must be in the marked zone. A miss repeats the call. The HUD tracks hits in the current zone and zones completed out of three. Only verified human target hits count. After two hits per zone (six total), Ellis calls the twelve athletes into a huddle and thanks them. The player chooses a position and confirms Start 6v6. Resuming here returns to the huddle. Ellis observes beside the net and the teammates stay in the bleachers across the defense-to-serving fade. The serving lesson opens on a topspin jump serve for both the demo and the player.

Career, serving camp and manual match serves use the low ballistic trajectory at the available pace. Stick-click height adjustment changes net clearance for spin and float. Unreachable aim points may miss. Topspin bend is bounded on slower serves.

Launch feedback fits the speed and its calculation on one line beneath contact timing. Career and manual match serves label the toss multiplier and show the technique rating separately from the speed equation.

Six-on-six scrimmages and games share Settings / Formations. Each setter zone has independent serve-receive and block-defense placements, in team-local court coordinates. On side-out the winning team rotates clockwise, and the player rotating into zone one serves. Saved marks are starting positions for live reads.
In every 6v6 rotation the libero wears a contrasting jersey and takes the saved spot of whichever middle is in the back row, on either team. The front-row middle stays on court. Both serve receive and block defense label the back-row middle slot L.

At serve receive, both rows keep left-middle-right order and each front player stays level with or ahead of the back player in the same lane and their opposite lineup partner. The libero inherits the replaced middle's slot. The editor shades the selected receiver's legal placement area. These limits end at serve contact and do not restrict block-defense marks.

All six default block-defense rotations use the same player-authored shape. From left to right the blockers are outside, middle, and setter or opposite. The libero covers left back, the back-row outside plays deep center, and the remaining defender covers right back. Each rotation can still be edited independently.

Indoor match spectators use the practice gym seats. Match replay uses practice LT/RT scrubbing and free camera controls. In 6v6, off-ball CPU hitters transition at service contact, shuffling with eyes on the ball or running for a chase. The back-row outside prepares a pipe; the front middle prepares a quick and reads opposing middle attacks. CPU middle sets usually use tempo 0 and occasionally 1. Only the designated setter may send a 0 or 1 to a pin, after a serve or free ball and with the hitter ready to approach. Transition and emergency pin sets use tempo 2 or higher.
In playable matches and career scrimmages only the controlled athlete shows a surname and stamina/timing ring. Spectator mode hides all player rings.
In setter-in-one offense the front-row opposite attacks left and the front-row outside attacks right. The pipe and the saved block-defense shape stay independent of this attacking assignment.

The receiving setter signals a quick or 31 before serve contact. CPU setters read the opposing middle and pin blockers to locate a pipe seam; the back-row outside attacks it at tempo 1. From behind the attack line the CPU setter redirects a middle call to another available hitter. Opening match replay freezes at the current instant with recent rally history available to rewind.
A back-row setter in 6v6 passes, sets and jump sets, but never approaches to attack, dumps or blocks, even after moving to the net.
On six-on-six pin and C-ball sets the pin establishes the block and the front middle closes inside it. CPU blockers press straight ahead unless a shoulder call or a strong repeated hitter read warrants reaching. The same-side back defender shuffles about one and a half steps deeper and toward the sideline, then holds ready.
Before release, an unproven 31 draws a short read step from the middle. A scoring 31 earns more shading on later rallies. The far pin can widen on the visible approach. On a pin set the blockers time their press for contact and angle their shoulders, forearms and palms back into court. A middle who misses the synchronized close still plants and jumps from their own spot, using the near hand when the seam is reachable.
An available CPU middle approaches and takes off on the signaled quick before setter contact on an in-system pass, including as a decoy. The CPU setter can choose the pipe only with an airborne middle and an open seam at release. A middle set continues the same jump through contact. The middle aims to start the approach at least 2 m from the projected setter release point, measured across the floor. On a deep pass where the middle remains the selected outlet, the grounded runner opens that space before stepping in diagonally. If the pass arrives too quickly to establish the full runway, the hitter starts from the available space. On a grounded middle attack, the plant and jump carry target the ball independently of shot aim. The swing presents the palm for actual swept contact. CPU sets that travel more than 5.5 m across the court to an off-net front-row outlet at tempo two or three allow more flight time so the hitter can meet the ball with the palm.
In 6v6 the outside blocker leads a pin double block. A CPU middle closes inside and takes off with that blocker, including a human releasing a charged jump. CPU defenders use the authored reception grid for reachable digs. A CPU blocker tracks upright at the net and uses the deeper squat only during the final takeoff load. The knees track outward over planted feet. The elbows extend during the rise, before the palms press at the apex. Both palms open with fingers spread. A deflection that goes up is a soft block. Its outgoing speed retains 10–20% of the incoming speed according to effective Blocking, with 15% at a rating of 50.
In 6v6 the CPU setter lands, releases toward the setting base at position 2.5 during the attack, and prepares for second contact if a teammate covers the block. The user keeps control of a human setter.

In 6v6 an in-system quick runner takes a spike approach and draws the hitting arm even as a decoy. In sixes, rushed approaches preserve the visible rearward sweep of the same authored plant, including middle quicks. Against a pipe the middle blocks centrally and front-row pins close from their own sides. Grounded CPU attackers clear the path to second contact. Shoulder contact disrupts the hitter for this set only.

In 6v6, honor a called quick when the middle is up. A tempo-one pipe also requires the back-row outside to be lined up with the chosen seam and within a plant and jump of contact. If the outside cannot run that seam, use the available airborne middle.

In setter one, the outside and opposite keep their reversed pins when transitioning to block. A ready middle decoy and unavailable pipe leave a called pin set available.

On an attacking first pass in 6v6, the mapped A button calls the eligible controlled hitter for the current set. A CPU quick to a middle already in flight targets the hitting shoulder and remaining jump time. The projected travel includes the lateral lunge and the easing of airborne glide, so a slide or crossing quick does not trail the hitter.

An accepted attack call supersedes a CPU setter’s planned dump or fake on that pass. Once the setter has committed to a second-ball swing, the call window closes. CPU setters compare the scoring prospects of available attack routes and a shallow left-hand dump. Routine dumps are spaced at least ten team setting opportunities apart. An exceptionally open dump can bypass the cooldown. An airborne middle committed to the hitter stays with the block until landing while teammates cover the dump.
In shared match play, a CPU setter aiming a dump reads the positions of all opposing players. The setter compares short, deep and cross-court gaps, accounts for blockers at the tape, and favors the shorter delivery when defenders cover two targets equally well. A hand dump that cannot clear the tape and land in court falls back to a set.

A CPU hitter can shorten the approach on a low set. Evaluate descending contact heights in flight order and allow the shortest reachable plant before falling back to a save. On a deep C-ball outlet, the CPU presents the palm earlier in the swing and still needs a swept hand contact to hit the ball.
A CPU player reversing a committed shuffle brakes at twice their normal acceleration while momentum still carries them away from the new target. A CPU pin blocker keeps closing while there is time. With 0.24 seconds or less left, a blocker within 0.68 m of the attacking lane can plant for a partial block. If a pin hitter misses the running plant, they check whether a two-, three-, or four-step approach can still reach the set before switching to a save. When several attack routes are available, the CPU setter favors the best scoring estimate. Time since the last set helps break close reads. Player calls and reads of an open pipe still take priority. At release the CPU setter checks whether the middle has actually jumped. If another player takes second contact, they recheck the intended hitter and the middle's takeoff before releasing. If the planned quick is unavailable, the setter looks to a pin. An explicit player call still takes priority. Airborne middle sets preserve the selected tempo. Zero aims near the jump apex. One allows up to 75 ms more flight while the middle is still within striking reach. The hitter times the arm drive to the incoming ball and evaluates reach at the predicted height of the ongoing jump. The release trace records the tempo and jump handoff. On a match spike the ball must intersect the swinging hand. A hard drive needs a forward-moving palm presented behind the ball. Brushes of the fingertips, wrist or an awkward reaching hand deflect at reduced pace. Match replay records the resolved swinging arm on the release frame. A decoy swing has no contact target. On a middle quick, the adjacent CPU pin blockers keep their outside shoulder positions clear of the middle blocker's approach and landing lane. While defending a pass or set at the net, front-row players keep their left-to-right blocking order. A moving CPU blocker brakes at a planted teammate's shoulder. Setters returning to base and liberos covering a released set use the nearest open cover spot when a teammate occupies their usual spot. They return to their usual spot when it opens. During serve receive and the first pass, off-ball CPU hitters route around the passer on the way to their approach spot. The setter keeps priority for second contact. A reachable front middle already blocking the CPU setter's route to an imminent second ball takes over and sets a pin at tempo two or slower. A libero covering for the setter can play the second contact. The six-on-six CPU excludes the active libero from spike and setter-dump choices in either middle rotation.
The libero always sets a pin on second contact, including on recycled balls, player calls and scripted lab feeds. A saved middle target cannot override that choice. A diving second contact in 6v6 sends a tempo-two or higher outlet to a pin, including on a player call or a scripted lab feed.

In six-on-six auto defense the CPU front middle tracks the opposing quick runner’s visible approach across the net after the defender’s reaction delay. If the setter delivers the quick, that defender can block immediately. A decoy by itself does not trigger a jump. On a confirmed 31 the front middle still jumps after a late close. The near pin can join. Each blocker reaches straight above the shoulders when square and leads with the nearer arm when late and outside two-hand reach.

In six-on-six matches, the CPU libero starts hitter coverage when the set leaves the setter. Before release, the libero holds normal positioning, yields the setter lane, and remains available for second contact. The libero runs toward an open spot behind and to the side of the actual set target, including middle, pipe, and C-ball sets, and stays in support through the swing. A libero taking second contact can move once their set motion finishes. Human movement remains under player control.

On a six-on-six overpass, each team assigns its nearest front-row player to contest the ball at the net. This also applies when the controlled player or back-row setter is standing directly underneath it.

In playable six-on-six, when the setter receives or digs first contact, the pass targets the active libero. The CPU libero jump sets to an available pin when a back-row takeoff can reach the pass. Airborne contact may cross the attack line. A front-zone or unreachable hand set calls for a bump set. During attack preparation, D-pad up and down choose the tempo of incoming CPU sets to the controlled hitter. The spike aim marker follows the selected floor target. Both teams gather and exchange high fives between points before returning to formation. Hold A to skip the gathering.

In 6v6, first-contact passes aim for the designated setter unless the setter passed. An attacker calling with A requests the subsequent set and cannot claim the second touch by holding reception input.

Play > Block defense scenario uses the shared 6v6 match outside career progression. Set the defending and attacking setter rotations independently, choose an in-system or out-of-system first pass, and give left side, middle, pipe and right side their own tempo from 0 to 3 or X to disable. The attacking CPU draws uniformly from the enabled routes for each set. In setter one the opposite hits on the left and the front outside on the right. Before release the six-on-six middle reads the setter and visible quick approach. The intended set stays private until release. Run starts with the defending team serving to the receiving team. The scenario pass target applies at reception contact. WASD moves the lab camera, middle-button drag looks around and the wheel zooms during setup, play, placement and replay. F2 or Pause & place freezes the live rally or current replay frame. Dragging a player records their actual and intended team-local court coordinates alongside the rally time and all twelve positions in user://block_defense_positions.jsonl. Finish placement restores the original positions.
Background CPU training starts from the training lab’s Start control. Opening the game, the demo or the lab leaves training stopped unless a run is already active.

The block defense lab always runs both teams under CPU control, including the created athlete. During the opening pass, set and attack, a placement also teaches the selected role an off-ball movement target for the matching rotations, hitter, pass quality and early/middle/late flight. Later edits replace that target. The lab uses normal court movement and prioritizes ball contacts. Scenario teaching data stays local to the lab.
Reset restarts the lab at the serve with the current rotations, pass quality, enabled attacks and tempos. Each team starts with both middles at 6′5″. Every other athlete, including each libero, draws a height from 5′11″ through 6′4″ once. Click a court player to edit their body measurements and trained skills in the right panel. Body-dependent ratings show the effective value alongside the skill when it differs. Edits follow that athlete through substitutions, resets and future launches of the lab. Replay preserves the recorded poses and applies edits to the live athlete on return. The lab roster is saved separately from career.
The lab's Spike hand hitboxes toggle shows the swept palm, fingertips and wrist volumes in live play and replay. Changing the hitting hand mirrors the athlete's swing, approach and physical contact hand, with readable uniform numbers. Replays retain the recorded handedness at each frame. Replay controls and the timeline stay centered inside the viewport and wrap on narrow windows. Live 6v6 clean kills, stuff blocks and block-outs save as editable match replays. Open Attack options, then Saved highlights in the lab to review the full pose and ball history with the free camera and slow motion.

In sixes, a block resets the team contact count to zero. Teammates cover a blocked attacker and direct the first pass to the setter (or the libero when the setter digs). The attacker cannot play their own immediate block rebound. Front pin hitters release outside the sideline to approach diagonally. Middles carry their pre-set jump and swing preparation through a quick. The middle turns toward the net on the plant and keeps their attack rotation within a forward arc. Through contact, the upper-arm roll is bounded while the elbow and palm follow the swing. Airborne spike turns use half their former speed. Match hitters draw both arms back during the plant, including a shortened draw on a rushed two-step approach. Pin hitters start the arm draw during the run-in, and the plant carries that pose through the last steps for either hitting hand. The 51 opens about 1 m toward zone four from the setter’s projected contact. The 31 opens farther along the net. The middle plants deeper when the setter is off the net and holds the arm draw until the set releases. The setter leads the hitting shoulder and places the quick within palm reach. A close off-net middle uses a forward shovel or roll rather than driving a backward hand graze. A CPU middle's fingertip or wrist glance can absorb up to 30 percent of its sideways velocity to keep a playable ball inside the sideline. The touch keeps its forward speed, lift and spin, and needs an actual hand collision and a trajectory that clears the tape. Quick sets spend slightly longer in flight to meet the hitting shoulder. Both CPU pins stage for a quick set during the first pass and time their takeoff to the released trajectory. Emergency libero outlets allow extra runway time for either pin. A diving outlet gives a CPU pin hitter room off the net for a controlled roll over the block. Zone-four hitters use the outside runway as soon as they read a long high set. They brake any retreat, start the plant earlier, and keep their body under the projected contact with the ball slightly ahead. Their hitting hand presents the palm early on the descending ball. Long outlets into that runway use more flight time and a contact point slightly off the net. CPU rally endings should typically come from a shanked dig, an untouched ball in court, an uncovered stuff block, or a block-out. An attack miss or net error can still happen on a difficult ball. A back-row opposite can run a C ball in transition. The opposite backpedals toward a spot 2.9 m behind the target, including after passing first contact. The setter budgets time for remaining retreat and leads the run into the court. The hitter plants behind the attack line, rises slightly earlier with a lower jump, and presents the palm at contact. CPU hitters read shallow and deep zone-six seams between defenders alongside line and crosscourt. C-ball attackers can use line or a seam when open. A shallow seam requires enough height to clear the tape on a committed swing. Front pin hitters retreat early to make room for a full approach, favor three steps when time and space allow, and shorten the timing on rushed sets. A right-hander in four and a left-hander on the right, including C balls, stage outside the sideline for a 45-degree approach. Front pins shorten their retreat in transition while keeping the diagonal. Their plant and forward carry fit the space to the hitting shoulder on short approaches. Fast pin sets keep the takeoff runway outside the sideline, including the diagonal entry for a right-hander at four or left-hander at two. Once a pin set releases, the hitter runs from their current position directly into the plant along the entry angle. A back-row hitter may first backpedal to clear the attack line. Deep crosscourt is the natural swing from that approach, and an open crosscourt drive is a stronger option against a single block. They turn for line or take sharp angle only when the read favors it. A hitter who misses wide gives that sideline more margin on the next attempt and looks for a safe deep crosscourt or seam ball. Their post-contact pike grows with actual approach carry. Set height follows the hitter's effective spike reach, adjusted for stamina. CPU setters try a continuous range of front-pin depths, up to 1.50 m for elite setters. Direct kills and block-outs reinforce successful distances. Missed swings and stuff blocks encourage a different depth. The setter takes prior results from similar spike reach, arm swing, athleticism and approach handedness into account when setting a new hitter. The lab Body panel shows full-stamina Spike Touch from height, wingspan, standing reach and the scaled approach jump. The setter takes second contact if reachable, followed by the libero and then another reachable teammate. The backup can break out of a grounded follow-through and use a lower forearm contact when the overhead window closes. The setter and diggers turn and run when a playable ball beats them overhead. On first contact, nearby defenders shuffle with a steady court-facing stance. A long chase commits the feet to the intercept, and the receiver keeps that heading through the final plant. The authored receive starts from the defender’s current facing and blends into recovery even when another player touches the ball. A committed dig keeps its pose through the attempt. On a short dig the athlete stays square to the play. Straight retreats use the backpedal at every distance. A long diagonal chase can turn up to 105 degrees from the net, and the defender holds their contact heading through recovery. A mirrored contact flips the lateral axis while retaining the actor's forward and up axes through the pose and root updates. The final live turn limit measures the forward axis directly so an authored reflection cannot reverse the defender at the start of a dig. An authored dive starts close to contact so the defender can keep moving their feet until the launch. CPU first-touch movement is capped through both the chase and the animation. A ball can drop if the defender cannot reach it at that pace. CPU defenders use their Reflexes rating to determine when they can react to the new flight. A ball that has passed an early reception volume before the read can still be played in a later reachable volume. Blockers press toward playable court, and a wipe that lands out is labeled Block out. CPU digs aim at the pot near the middle of the attack line. The placement radius and height scatter grow with impact speed and lower defense skill. The pin line defender backpedals deeper, up to the baseline. Floor defenders in sixes learn repeated untouched kills by hitter and attacking lane, with separate front- and back-row reads. On the next matching set, the closest back-row defender shades toward the repeated landing and nearby teammates take smaller steps to cover the seam. Each adjustment fits inside a two-square-metre circle around the normal assignment. Lab repeats retain the read. A fresh match reset clears it. On a pin set the line defender shades toward the sideline based on the hitter's lane before the swing, keeping their assigned lane and backpedal. The far blocker drops off the net when the pin and middle are closing a double block. CPU defenders show LT as they focus before a dig, including in replay. A spike that fails to cross the net raises one alert at impact and archives up to ten seconds of video with its contact diagnostics. In Block Defense Lab, the alert pauses the rally at the impact frame and opens the shared replay controls. It saves up to ten seconds of editable replay frames alongside the contact diagnostics, and queues a chat notification. Return to rally resumes play. The Lab also pauses and saves an incident for balls that go under the net, untouched attacks off a set to the front-row middle that launch below 57.6 km/h and land past a sideline on the other half, and a CPU first-contact defender turning at least 170 degrees from its heading at the start of that flight. The Lab and playable offline matches capture an untouched dig that lands in court after a perfect-timed contact attempt within 15 cm of the ball. CPU timing is measured within 55 ms of the authored contact. The Lab also freezes when the intended hitter completes a swing without touching a set or the untouched set lands. The trace records the intended hitter, setter, tempo, release target and swing state. Each incident has its own chat alert. Block Defense continues the dead-ball flight and shows the bounce for about 1.5 seconds before repeating. Indoor match balls hit the shared gym wall colliders and rebound with an audible impact whether they reach the wall before or after the floor. The block defense replay can show the set decision, actual hand contact, ball speed and projected net clearance at the selected frame.

In Block Defense Lab, click a player to inspect their decision with Player decisions enabled. A thought bubble above the selected athlete shows their active assignment in live play and the recorded decision on the selected replay frame. A CPU setter sprints to the projected contact stance and squares up as they reach it. CPU setters check reach in the same square-to-four stance they move into and take a standing set before resorting to forearms when reachable. Second-ball coverage accounts for each player's current travel direction and acceleration. A high pin set from a dive can still be attacked if the hitter has enough time, reach and runway. A lower or rushed diving outlet uses a controlled return. Older replays can show the contact details they already recorded.
