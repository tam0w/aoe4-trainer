# Siege deployment in Live combat

When controlling siege, give the attack order from a safe distance. The engine moves into range, deploys and takes aim. The longer deployment makes a trebuchet particularly vulnerable if the target keeps moving. When retreating, allow time to pack before the wheels start turning. Repeating the move order leaves that timer alone.

## Reference timings

The [Season Three release notes](https://www.ageofempires.com/news/age_of_empires_iv_update_24916_season3/) describe automatic deployment, packing and pursuit on a direct attack. The [Weapons Masterclass](https://support.ageofempires.com/hc/en-us/articles/4418736198292-6-Weapons-Masterclass) explains acquisition and reload. The numeric references below come from the primary weapon of each selected unit in [AoE4 World data revision 4152ba7](https://github.com/aoe4world/data/blob/4152ba70724e8561c919032e6f0d3c5fbbd26c59/units/all.json). The project pins that data to game version 17.1.12388.

All values are seconds. Aim plus wind-up is part of the firing interval. Deployment happens once on entering firing position.

| Reference engine | Deploy | Aim + wind-up | Interval | Pack |
| --- | ---: | ---: | ---: | ---: |
| Counterweight trebuchet, French III | 3 | 1.125 | 11.375 | 2 |
| Mangonel, French III | 0 | 0.25 | 6.875 | 1 |
| Springald, English III | 0 | 0.375 | 3.125 | 0.25 |
| Bombard, English IV | 0 | 0.5 | 5.375 | 1 |
| Culverin, Abbasid IV | 0.25 | 0.5 | 3.625 | 0.25 |
| Ribauldequin, English IV | 0.25 | 0 | 5.25 | 0.25 |

For the mangonel, the existing editor option controls the 0.25-second aim stage. Packing still takes a second with aim disabled. An Attack Ground order queued ahead of a retreat releases the volley before packing. Projectiles already in the air continue their flight. The same packing rules apply to chasing a marked unit out of range, walking to a ground target, or boarding a ship.

## Assumptions to check against a recording

The data gives durations. The simulator models deployment and aiming as sequential. It keeps deployment progress when changing targets in range, clears aim when packing begins and continues reload during movement. If an engine reverses direction halfway through deployment it takes half its usual packing time. This proportional reversal rule is an estimate. A new movement order cannot reset the weapon cooldown.

Run `.tools/godot --headless -s tests/test_siege_timing.gd` to test the six first releases and packing delays on the 30 Hz clock, repeat fire, redirection, pursuit, transport and queued orders. Allow one tick for initial target acquisition and round each timer up to a simulation tick. In retail footage, compare the first firing frame from rest, the next shot at the same target, and first wheel movement after ordering a retreat. Repeat after interrupting deployment at one quarter, one half and three quarters. A timing mismatch on the first shot alone would suggest a deployment or acquisition issue.

Projectile steering is a separate measurement. The [Season Nine preview](https://www.ageofempires.com/news/age-of-empires-iv-season-nine-update-preview-12-0-1974/) lists 0.75 tiles per second of mangonel tracking and a 0.5-tile blast radius. The preview gives no tracking duration. Compare direct and ground fire against a crossing target at short and long range before inferring how far rocks can turn.
