# Cavalry charges and spear screens

A cavalry player can start a run from open ground, move around a spear line, or close with a move order and attack at short range. A defender can stop spearmen in front of a vulnerable unit, hold a line, or attack-move into the path of a charge. A move order through the riders leaves the spearmen vulnerable.

## Live combat

- Knights and horsemen start a charge automatically when they acquire a land unit or siege engine between 1.5 and 4 tiles away. An explicit attack can begin farther away and the charge starts when the rider reaches this band. Local target acquisition is also limited by the unit’s normal pursuit range. Buildings, ships and paths obstructed by water are excluded.
- A charging rider closes at 120% of its usual speed for up to three seconds. An order to move away or switch targets cancels the run. A canceled approach needs half a second to reset. A completed or intercepted charge has a longer recovery.
- At 0.7 tiles the knight’s lance deals 36 base melee damage. Ordinary sword hits deal 24. Horsemen retain their usual 11 damage and applicable target bonuses. Armor and upgrades apply to both hits. A charge can hit only once.
- Idle spearmen and those holding position, patrolling or attack-moving stop to face an incoming charge. A normal move or a direct pursuit overrides this behavior. The spear has to lie within 0.45 tiles of the approach line, between the rider and its target. A spearman can protect a unit behind it.
- Spearmen begin raising their weapons when cavalry comes within 1.8 tiles. They need 0.2 seconds to set. At 0.92 tiles the rider loses the lance hit, stops for 1.5 seconds and takes a normal counterstrike if the spear’s weapon is ready. The spear can reset after 0.25 seconds. Orders given during the stun take effect when it ends.
- The same rules apply to both sides. Live combat uses a 30 Hz clock. The pre-movement check lets a guard intercept before a rider can hit, independent of which was spawned first. Practice combat keeps its previous timing.

## Evidence and limits

[Winter 2021](https://www.ageofempires.com/news/age-of-empires-iv-winter2021-update/) documents automatic bracing during attack-move. [Season Two](https://www.ageofempires.com/news/age-of-empires-iv-update-17718/) describes the closer trigger and using spearmen to protect siege. [Update 16.1.9737](https://www.ageofempires.com/news/age-of-empires-iv-update-16-1-9737-and-yue-feis-legacy-dlc-release-preview/) specifies the 0.25 second Spearwall cooldown.

The [pinned unit data](https://github.com/aoe4world/data/blob/4152ba70724e8561c919032e6f0d3c5fbbd26c59/units/all.json) supplies ordinary weapon values, class bonuses, armor and movement speed. Its standard English knight entry omits the lance. [Player combat calculations](https://www.reddit.com/r/aoe4/comments/ttkjno/) give 36 damage for the Castle Age charge. [Historical balance notes](https://www.reddit.com/r/aoe4/comments/pq3hdm/) inform the 15 second knight and 10 second horseman recovery. These are estimates for a generic roster. The trainer approximates the exact run-up distance, speed, directional checks, animation timings and stun. It does not model civilization bonuses or infantry charges.

## Regression checks

Run `.tools/godot --headless -s tests/test_charge.gd`. The isolated fixtures compare a lance strike with ordinary melee, a flank with a frontal run, a timely stop with a late one, and plain movement with attack-move. They also cover interrupted charges, orders while stunned, recovery, mixed terrain, initiative in both spawn orders and a multi-unit screen protecting a mangonel.
