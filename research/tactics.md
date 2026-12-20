# Practising against an opponent who moves

These four optional behaviors simulate orders an opposing player might issue in Live combat. They have no effect on your own units. Leave them off to practise against the ordinary guards and raiders. Turn on one at a time to diagnose which response costs you a fight.

| Enemy placement | Behavior | What to practise |
| --- | --- | --- |
| Archers, crossbowmen or handcannoneers | After firing, step away from nearby melee units during reload. Prefer cover behind friendly melee units. | Approach from two angles, or force the archers toward a shoreline. Chasing in a straight line gives them space to fire again. |
| Wounded land troops | At 35% health or lower, move behind a nearby ally or away from danger. Resume the original order after the retreat. | Decide whether to finish the exposed target or switch to the unit screening it. |
| Knights or horsemen | If spears block the path to an exposed target, ride around the screen and attempt a charge. A raid's chosen target class takes priority. | Move the spears to the new lane and stop them in time to brace. A fixed screen can leave a flank open. |
| Mangonels | Favor a tight group in range, especially ranged infantry. Choose the aim point before release. | Split the group or dodge after launch. An isolated unit nearer the engine may fail to draw fire. |

## Evidence and limits

[Official update 9.1.109](https://www.ageofempires.com/news/age-of-empires-iv-update-9-1-109/) describes AI decisions about weakened targets, class bonuses and switching opponents. The [Winter 2021 update](https://www.ageofempires.com/news/age-of-empires-iv-winter2021-update/) documents spearmen bracing against charging cavalry during attack moves. Players discuss [pulling cavalry to the side and baiting spears](https://www.reddit.com/r/aoe4/comments/15cujgq/) and [screening ranged troops](https://www.reddit.com/r/aoe4/comments/ybv8zs/). These examples inform the tactical choices. The thresholds below are trainer settings. They have not been measured against retail AI.

- A unit checks movement options roughly every quarter second. Orders use its existing speed, terrain, attack timing and collision rules. A move cannot fire a weapon, heal the unit, or grant immunity. A retreat lasts up to 2.4 seconds and can repeat after six seconds.
- The opponent sees nearby active units in the simulator. There is no fog of war or inference from your queued orders. Riders test a small set of routes around the current spear line. If none fits, ordinary combat takes over. A new spear position can interrupt the final charge.
- Mangonels estimate density around each legal target inside a radius of about 0.69 tiles. The ordinary [volley model](volley.md) determines which stones hit. The opponent has no prediction of where a moving unit will be when they land.
- [Pinned AoE4 World unit data](https://github.com/aoe4world/data/blob/4152ba70724e8561c919032e6f0d3c5fbbd26c59/units/all.json) supplies the underlying weapon and movement values. Scenario speed overrides still apply.

The isolated fixtures in `tests/test_tactics.gd` compare enabled and disabled behavior. They also check attack cadence, an obstructing shoreline, a lost target, an intercepted flank, a successful dodge and a retreat that rejoins the raid.
