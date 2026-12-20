# Dodging mangonel shots

## Practice

In **Live** combat, a mangonel fires at an enemy's position at release. With [aiming](mechanics-transfer.md) enabled, the engine must first acquire its target for 0.25 seconds. Watch the arc and move the exposed group after release. Sending a different squad through the same spot can get that squad hit. Killing the mangonel prevents its next attack, but the three airborne stones still land.

Select a mangonel and use **Attack ground** (G with the trainer bindings). Click a position where opponents will be when the volley lands. The engine approaches if needed and keeps firing there until redirected. To leave after one shot, queue a move with Shift before release. Ground shots can damage or kill opponents. Only a targeted shot that actually strikes its intended unit earns direct focus credit.

For a dodge exercise, start at seven or eight tiles of separation. At eight tiles the flight lasts about 1.14 seconds. A crossbowman takes about 0.78 seconds to move the full 112 world units from the aim point to the outermost edge of the blast envelope. That leaves roughly 0.36 seconds to react in the worst direction. Give the player time to select a vulnerable group before the first shot. Shorter distances can leave too little time to get clear.

A unit earns dodge credit when it was in at least one actual blast area at launch, received a fresh move order after launch, and is alive and clear of all three blasts when they land. An early retreat can save lives without testing the reaction. Garrisoning, moving a safe unit or starting a move too late also earns no dodge credit.

## Sources and approximations

- The [pinned AoE4 World data](https://github.com/aoe4world/data/blob/4152ba70724e8561c919032e6f0d3c5fbbd26c59/units/all.json) gives the French base mangonel three stones, a 3–8 tile range and a 6.875 second attack cycle. Each stone deals 10 siege damage plus the applicable class bonus. A base crossbowman has 80 HP and takes 20 damage per overlapping stone.
- The [official Season Nine preview](https://www.ageofempires.com/news/age-of-empires-iv-season-nine-update-preview-12-0-1974/) describes a half-tile blast per stone, half-tile spread and reduced tracking of moving targets. The trainer uses that blast size with a fixed triangular pattern. Each stone lands 0.375 tiles from the aim point. This makes overlap and partial hits reproducible.
- The trainer estimates flight speed at seven tiles per second. The pinned weapon interval describes the attack cycle and gives no projectile velocity. Flight time depends on distance and rounds up to a 30 Hz tick. There is no tracking after launch, friendly fire or terrain obstruction of the arc. All three stones arrive together. Other weapons retain their existing behavior.

The focused test suite in `tests/test_volley.gd` covers release, damage, dodges, ground targeting, simultaneous volleys, source and target death, command changes, restart and Practice compatibility.
