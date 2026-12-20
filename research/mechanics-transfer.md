# Timing for ranged micro

The previous simulation delivered a hit on the first tick in range. An archer could acquire a target, deal damage and start moving again before a player had time to see an attack. That rewarded retreating too early. Aiming in Live combat now gives both players and opponents a firing window.

## How to practice

Focus a target or attack-move. Wait for release, step away while reloading, then resume firing. If you retreat during aim the shot is canceled. An order aimed at a different opponent or a different ground position requires fresh aim. Repeating the same order preserves aim. An airborne mangonel volley can still land after the engine retreats or dies.

The [official weapon guide](https://support.ageofempires.com/hc/en-us/articles/4418736198292-6-Weapons-Masterclass) explains why the target acquisition period prevents shooting on the move and gives the archer's aim and reload times. The [pinned AoE4 World data](https://github.com/aoe4world/data/blob/4152ba70724e8561c919032e6f0d3c5fbbd26c59/units/all.json) supplies these values for the trainer's reference units. All times are seconds. The interval includes aim, attack, wind-down and reload.

| Unit | Aim | Attack | Wind-down | Reload | Interval | Tiles/s |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Archer, French III | 0.25 | 0.125 | 0.5 | 0.75 | 1.625 | 1.25 |
| Crossbowman, Abbasid III | 0.25 | 0.125 | 0 | 1.75 | 2.125 | 1.125 |
| Handcannoneer, French IV | 0.25 | 0.125 | 0.5 | 1.25 | 2.125 | 1.125 |
| Mangonel, French III | 0.25 | 0.125 | 2.5 | 4 | 6.875 | 0.75 |

The trainer resolves acquisition on a 30 Hz simulation clock. Its first target check runs at 0.033 s and a ready weapon releases at 0.300 s. Fractions carry forward, keeping sustained fire within one tick of the expected schedule. Reload continues during retreat. Interrupting the final aim requires a new acquisition. This interruption policy is a modeling choice pending frame measurements. The editor's aiming option applies to the four units above. Older files without the option keep their original timing.

## Release and impact

The [official projectile example](https://support.ageofempires.com/hc/en-us/articles/4418736198292-6-Weapons-Masterclass) treats projectiles as separate objects. In Live exercises with aiming enabled, ranged infantry and defensive buildings commit to a target at release. The simulation saves the launch point, damage, target and issuing command. A later move, change of target or death of the shooter leaves that shot in flight. A target that dies, boards or enters shelter becomes ineligible. A shot cannot transfer to a new victim.

This matters when several archers focus one rider. They can all release before the first lethal hit. The extra shots cost time. A later focus command cannot earn credit for an arrow fired automatically. Kiting is measured from release, while damage, kills and direct contact are measured at impact. A new attempt clears all shots.

The pinned table omits projectile speed. As a provisional value, a five-tile shot takes 0.24 seconds, the earlier visual duration. Shorter shots arrive sooner. Release distance sets the arrival tick and the projectile follows the chosen target. We need retail footage to measure weapon-specific speeds, flight against a moving unit, garrison timing and the projectile path. Older instant-release setups keep their previous ranged behavior. Naval shots and direct-fire siege other than the mangonel resolve on release.

## Remaining differences worth measuring

- [Season Nine notes](https://www.ageofempires.com/news/age-of-empires-iv-season-nine-update-preview-12-0-1974/) describe a 0.5-tile blast and 0.75 tiles/s of tracking. Our [volley model](volley.md) fixes the destination on release. The notes leave the tracking duration unclear. Applying full tracking throughout the estimated 8/7-second flight would leave a fleeing crossbowman only about 0.43 tiles of relative travel before impact. The exact timing matters for fair dodge windows. The [one-second packing delay](siege-timing.md) now applies to the mangonel.
- [Charge and brace](charge.md) use explicit approximations for approach, recovery and stun durations. [Patch 17.1.12388](https://www.ageofempires.com/news/age-of-empires-iv-17-1-12388/) confirms a visible charge cooldown for knights. Measure this timer before retuning recovery. A normal knight sword now has its [0.5-second wind-up](melee-timing.md). Pursuit tolerance remains approximate.
- Base movement uses 128 world units per tile, giving knights 208 and horsemen 240 units/s before a charge. The editor can override raid speed. No shipped enemy placement used an override in the 38 files audited. Formation separation and pursuit can still change effective group speed.

## Checks

Run `.tools/godot --headless -s tests/test_attack_timing.gd` and `.tools/godot --headless -s tests/test_projectiles.gd` for acquisition, retargeting, interrupted aim, cooldown carry, queued moves and launched shots. The companion suites cover stats, combat, charges and volleys.

For retail comparison record a custom match at normal speed, using a fixed camera and units with no upgrades. Mark the frame of the attack order, projectile release, first damage, move order and first movement. Compare five uninterrupted shots with orders immediately before and after release. Repeat at short and long range. For mangonels, compare a ground attack with a direct attack against a perpendicular runner. Change the runner's direction after release to isolate tracking. For a knight, compare a close sword strike and a long charge, recording when the cooldown appears and ends. Repeat against a stopped spear and an advancing spear. These are proposed retail checks. No retail footage was measured in this audit.

### Recording a reference run

Run `godot --headless -s tools/measure-combat.gd -- dist/combat.csv` after exporting the web build. Choose an unused path. This records 18 isolated encounters. It does not modify the library. The columns give the reference units, their civilizations, initial distance between centers, event, simulation tick, seconds since the order and remaining target HP. Launch and damage can share a tick. The withdrawal order is issued after the release tick completes. A siege engine's first retreat step includes time spent packing.

1. Pick the matching civilization, age and target in an AoE4 custom game. Use normal speed, no upgrades, level ground and a stationary victim. Record build and patch. Buildings have a footprint in the game, so note whether distance was measured to the center or the edge.
2. Use a fixed camera and capture the input, release cue, health change and first retreat movement. Record the video frame rate. Compare the same intervals on five runs. Separate command latency from wind-up and flight time.
3. Divide each frame difference by the recording frame rate. Compare the median and range to the simulator's ticks. Flag a mismatch if it changes the correct action or falls consistently outside measurement uncertainty. Keep the clip reference with any correction. A slow-motion replay without a known playback rate cannot establish a timing constant.

The harness measures the simulator only. The trebuchet, for example, currently deals damage on the release tick. That row exposes the missing flight model for comparison.
