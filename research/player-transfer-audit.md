# Does practice reward the right habit?

The editor makes focused repetition much easier. Several scenarios still award a clean result to habits that would lose time in a match. Treat times as a diagnostic on a specific exercise. A faster first order by itself is weak evidence of improvement.

## What players report

- A [Gold review](https://www.reddit.com/r/aoe4/comments/1kcft2s/stuck_in_gold_rank/) flags repeated short Town Center gaps. A [player tracking idle time](https://www.reddit.com/r/aoe4/comments/1u90a79/ways_to_improve_on_tc_and_worker_idle_time/) already knows the relevant hotkeys.
- A [player describing reinforcements](https://www.reddit.com/r/aoe4/comments/1cjv0f1/) loses control of groups when new units arrive mid-fight and falls back to selecting the whole army.
- A [Platinum replay review](https://www.reddit.com/r/aoe4/comments/1vt1xjo/platinum_can_someone_tell_me_what_i_did_wrong/) identifies late retreats from losing engagements. Selecting a marked knight trains one part of that decision.

These are examples, not estimates of how common each issue is.

## Method

Ran the Godot simulation with scripted selections, group keys, production commands, attack-moves, clicks and delays, using seeds 0–9. The scripts did not move units directly, modify scores or set the simulation clock. They have access to unit positions and health. Some tests deliberately use perfect target identification. They measure what scoring accepts, without testing human perception, mouse accuracy, browser key handling or actual improvement in ranked games.

Compared the December 14 archived source, the retained legacy rules loaded without an editor definition, and the new built-in definitions. The legacy path runs on today's simulator. It is a useful intermediate comparison, not a byte-for-byte copy of an earlier deployment. Scores below count passes on the named objective across ten seeds.

| Behavior | Dec 14 archive | Legacy rules | Current |
|---|---:|---:|---:|
| Sacred Sites, queue five villagers once and stop | 10 | 0 | 0 |
| Queue two batches up front | 10 | 10 | 10 |
| Queue five and top up at 15 seconds | 10 | 10 | 10 |
| Pull only the wounded knight 475 units west | 0 | 10 | 10 |
| Move all cavalry away | 0 | 0 | 0 |
| Initially select all cavalry, correct before moving | 0 | 10 | 10 |
| Move all cavalry then reissue to wounded knight alone after 0.22 seconds | 0 | 10 | 0 |

The old retreat ring rejected a sensible alternative. The current score detects a collective move even when quickly corrected. That is a useful precision test. It gives no separate credit for recovery. The production objective catches a single abandoned batch but still lets a player finish all required inputs in the first two seconds.

## Current scenarios

- **Stopping a raid.** Sent spearmen to the same position on the approach at four delays. At 0.8, 3.5, 6.5 and 9.0 seconds, successes were 10, 10, 2 and 0. There is real timing pressure. These thresholds belong to this exercise.
- **First order.** With the same useful attack at about 2.03 seconds, adding a wrong move at 0.50 seconds improved the displayed first-order time to 0.50 seconds. Both approaches passed ten times. Track first effective interception separately from first input and time lost correcting.
- **Managing control groups.** In isolation, recalling group 1 and moving west passed ten times. Moving east also passed ten times. Recalling group 2 passed zero times. In the full scenario an eastward first order passed the recall objective but lost the west defense. Correcting via type hotkeys gave a full score all ten times. A fixed sequence using the same times and destinations also earned full scores across all ten seeds. Link the recall to a useful order on the requested front. Keep a separate record of successful corrections.
- **Adding reinforcements.** Tested the first flank. Adding the newcomers and recalling the full group passed all three checks on all seeds. Selecting all military, replacing veterans or missing a recruit each failed the group checks while still winning the immediate defense ten times. This is a useful distinction. The report should say whom the player left out or pulled away.
- **Sacred Sites.** The isolated counterattack chose north seven times and east three times. All ten attempts opened with the camera already at the threatened site. For camera practice start elsewhere with two possible fronts and an alert. Preserve the local start for pure interception practice. The new mill defense checks a breach and a rout. The retained legacy version also checked workers got back to work.
- **Retreat decisions.** The wounded knight has a clear visual cue and a prescribed action. A harder variant could sometimes present a winning fight with no need to disengage, sometimes a single exposed rider, and sometimes a whole group that should fall back.

## First test with players

Use a fresh, unguided two-front setup before training. Record time from an alert to the correct local order, units pulled from the other front, and Town Center idle time. Repeat the weak action five times, then test on an unseen mirrored setup with hints off and different attack timing. Check retention the next day. A faster response with fewer wrong units and no extra idle time is a credible sign of transfer within the trainer. Ranked-game improvement would require match evidence.

## Follow-up after the training changes

The observations above describe the original audit. These are the results after the changes. I reran the same scripted mistakes on seeds 0–9. Each fraction is a count of in-simulator passes.

| Probe | Observed after the change |
| --- | --- |
| Recall group 1 and send it toward the western attack | 10/10 |
| Recall group 1 and send it east instead | 0/10 |
| Send group 1 the wrong way and repair the defense with type-selection hotkeys | 0/10 on recall, 10/10 on defense |
| Start isolated Sacred Site counterattack with the camera over the target | 0/10, split between seven northern and three eastern threats |
| First order sent away from the raid, followed by the correct interception | Response time 2.03 s with or without the extra move. The unnecessary move records a correction. |
| Queue two batches of villagers at the start and ignore the Town Center | 0/10 |
| Refill only once at 15 s, leaving the final fight unattended | 0/10 when the other objectives keep running through their deadlines |
| Refill at 15, 28 and 45 s while other objectives remain outstanding | 10/10 for sustained training |

Tests in `tests/test_army_catalog.gd`, `tests/test_camera_catalog.gd`, `tests/test_variation.gd` and `tests/test_training.gd` cover the scoring, alternate setups, and before/after comparison. The `--transfer` web check uses real browser inputs for a first camera-switching run, five repetitions and a full retest. Its timings include automation delays and should never be interpreted as learning.

A fixed script can still solve a fixed setup. **Same setup** intentionally preserves it for mechanics practice. **Vary setup** changes later attempts, and **Retest full scenario** uses an alternate layout where available. The comparison uses the objective index across related layouts. A different opponent, route, game speed or hint setting can change the difficulty. Only compare scores with those conditions in mind.
