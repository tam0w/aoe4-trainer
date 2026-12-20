# Melee timing in Live combat

To practise cycling knights, wait for the first hit before withdrawing. A charge hits as the rider makes contact. After a close approach or a recent charge, wait for the slower sword swing. A move during the swing cancels it. Reissuing an attack on the same opponent leaves the swing intact.

## Weapon data

The [official weapon guide](https://support.ageofempires.com/hc/en-us/articles/4418736198292-6-Weapons-Masterclass) distinguishes taking aim, starting an attack animation, delivering the hit and recovering. The simulator takes aim plus wind-up from the [AoE4 World unit data pinned for this project](https://github.com/aoe4world/data/blob/4152ba70724e8561c919032e6f0d3c5fbbd26c59/units/all.json). The attack interval already includes both phases. Adding the wind-up again after each interval would penalize slow weapons twice.

| Reference weapon | Start to hit | Time between hits |
| --- | ---: | ---: |
| English knight III, sword | 0.500 s | 1.500 s |
| French man-at-arms III, sword | 0.500 s | 1.375 s |
| French spearman III, spear | 0.250 s | 1.875 s |
| French horseman III, spear | 0.250 s | 1.750 s |
| Abbasid scout I, short sword | 0.375 s | 2.000 s |
| Abbasid villager I, knife | 0.750 s | 3.875 s |
| Torch against buildings | 0.750 s | 2.125 s |
| French ram II | 0.625 s | 5.125 s |

The simulator uses a common torch against buildings for melee units. The pinned scout entry omits a torch. The scout inherits the common torch in the simulator. A villager's torch reaches one tile and the military torch reaches 1.25 tiles.

The simulation tests range at 30 Hz. A knight already in reach on the first tick starts swinging at 0.033 s and strikes at 0.533 s. Fractional time carries over between swings. The same scheduling also covers naval attacks. The galley, hulk and carrack take 0.125, 0.750 and 0.500 s respectively to release their initial attack. A broadside still lands as one event.

## Interruptions and pursuit

[Patch 12.2.3327](https://www.ageofempires.com/news/age-of-empires-iv-patch-12-2-3327/) addresses cavalry attacking while moving after a quick change of orders. The trainer checks the active order each simulation tick. Moving, losing contact, boarding, dying or being stunned interrupts an unfinished strike. When switching opponents the attacker must start a new swing. Existing recovery time still applies.

A charge or a brace supersedes a normal attack. The trainer applies the special hit at contact and uses ordinary wind-up on subsequent swings. [Winter 2021](https://www.ageofempires.com/news/age-of-empires-iv-winter2021-update/) documents automatic bracing on attack-move. [Update 16.1.9737](https://www.ageofempires.com/news/age-of-empires-iv-update-16-1-9737-and-yue-feis-legacy-dlc-release-preview/) sets the Spearwall cooldown at 0.25 seconds. See [charge assumptions](charge.md) for the estimated timings and distances.

The attacker must begin a swing within normal reach. A strict range check every tick would let a fleeing villager interrupt every swing by taking a single step. Once the swing starts, the trainer allows extra reach against that same opponent equal to the opponent's movement speed multiplied by elapsed swing time, capped at one tile. Terrain restrictions still apply. This allowance, the target lock, the precise order cancellation window and attack recovery during movement are modeling choices. No frame measurements from the retail game were available.

## Verification

Run the Godot suites in `tests/test_melee_timing.gd`, `tests/test_charge.gd`, `tests/test_attack_timing.gd` and `tests/test_transport.gd`. They measure first-hit delay, sustained cadence, interruption, pursuit in both spawn orders, the transition from lance to sword, bracing during a swing and naval timing.

To check against a recorded match, keep the camera fixed at normal speed. Compare five regular hits against a stationary target with a separate run against a retreating target. Give a move order just before and just after the first health change. Repeat with and without a charge. Record attack start, movement, health change and the next hit separately so pursuit time and attack recovery can be distinguished.
