# Simulation

The trainer uses a pinned [AoE4 World dataset](https://github.com/aoe4world/data/tree/4152ba70724e8561c919032e6f0d3c5fbbd26c59) from patch 17.1.12388. This community project extracts stats from the game files. The browser uses the bundled table offline once loaded. The source and civilization fields identify the base unit behind each entry. For example, the generic knight uses England's Castle Age knight and the crossbowman uses the Abbasid version. This mixed roster uses standard Castle Age units where available, plus earlier basic units and the Imperial handcannoneer.

## Limitations

The simulation models local decisions. Opponents have no strategic planner or resource economy. Workers use short gathering routes and abstract loads. Repair costs, trade income, fishing income, age prerequisites, wall climbing, naval trade routes and civilization bonuses are outside the model. Construction is immediate and aging up uses two generic landmarks.

Movement uses unit centers and a graph of connected terrain regions. Large units can fit through narrow channels. Nearby fighters separate in live combat, but formations and collisions are approximate. Combat runs at 30 Hz. Live mangonel shots resolve on landing. Aimed infantry shots and defensive arrows also travel in Live exercises with aiming enabled. Naval broadsides and other direct siege attacks resolve on release. Charge timings, spear interception, projectile speed, splash, healing, garrison volleys and pursuit use trainer approximations. In practice combat, defenders have a health floor and raiders retreat at about 64% HP. Population limits apply to population-block exercises.

## Units

The editor has 26 mobile unit types and 18 buildings. It uses one representative per role. The [AoE4 World Explorer](https://www.aoe4world.com/explorer/civs/english/units) shows examples of the classes. The combined practice roster spans several civilizations.

| Role | Units |
| --- | --- |
| Economy and religion | Villager, trader, monk |
| Infantry | Spearman, man-at-arms, archer, crossbowman, handcannoneer |
| Cavalry | Scout, horseman, knight |
| Siege | Battering ram, siege tower, springald, mangonel, trebuchet, bombard, culverin, ribauldequin |
| Ships | Fishing boat, trade ship, transport ship, galley, hulk, carrack, demolition ship |

At 100% game speed one tile is 128 world units. Both armies use the same base movement, hit points, armor, weapon damage, class bonuses and attack intervals. A veteran spearman hits a knight for 28 HP after the cavalry bonus and melee armor. Ranged reach is measured from the unit center. Melee reach adds a 20-unit allowance for bodies. Reaction time comes from spawn distance and the warning before an advance. An explicit custom raid speed overrides movement in world units per second. Zero uses the unit's base speed. Saved pre-editor runs without a scenario definition retain their older timing and combat rules.

## Combat

The examples below use the default hotkeys. Imported bindings take precedence.

- **Knights.** A charge hits on contact. At close range a sword swing takes half a second. Pull out too early and the swing is cancelled.
- **Ranged infantry.** With **Aim before firing**, the target takes damage when the shot lands. Move after release and the shot continues. Changing focus cannot redirect a shot already in the air. Several archers may waste arrows on the same low-health target.
- **Siege.** Watch the progress ring or select the engine to check whether it is packing or deploying. A mangonel needs a second to pack after firing. A trebuchet needs three seconds to deploy and two to pack.
- **Mixed groups.** Nearby cavalry and siege given one move order travel at the slower pace. Give cavalry a separate order to chase or retreat at full speed.

The [melee](../research/melee-timing.md), [siege](../research/siege-timing.md), [ranged](../research/mechanics-transfer.md) and [formation](../research/spacing.md) notes distinguish reference data from estimates.

See [charge and brace timing](../research/charge.md), [mangonel flight and damage](../research/volley.md) and [formation movement](../research/spacing.md).

## Buildings

- Capital Town Centers and keeps fire on their own. Secondary Town Centers and outposts need defenders inside. Right-click an enemy to direct defensive fire. D resumes local workers’ jobs and F unloads everyone.
- Right-click a damaged friendly building or siege engine with villagers to repair it. Use F to explicitly garrison in a damaged building. Monks heal nearby allies or a chosen target.
- Right-click a farm to assign one villager. Mills take food, lumber camps take wood and mining camps take ore. X sends workers to the nearest compatible drop-off, then back to work.
- Universities research Elite Army Tactics, Biology, Siege Works and Court Architects. Each upgrade completes once, affects the relevant units or buildings and persists after the University is lost.

The trainer treats gathering villagers as carrying a load until they deliver it. See [shelter and production controls](controls.md#controls) and [combat mechanics](../research/field-combat.md).

## Transport

Troops route around lakes and vessels follow connected waterways. To cross a river, select the troops and right-click a friendly transport. The ship and passengers meet on the bank. The transport holds 16 units. Select the ship, press **Unload** (F by default), then left-click land on the destination side. A crossing objective checks where the passengers actually came ashore. After landing, use the original control group to select the troops again. Losing the ship also loses the passengers.

A dock shelters up to three fishing boats. Damaged ships near a friendly dock recover 3 HP per second. The trainer uses a five-tile radius and overlapping docks give a single repair bonus. The [Season Three update](https://www.ageofempires.com/news/age_of_empires_iv_update_24916_season3/) describes the repair rate. [AoE4 World’s transport reference](https://www.aoe4world.com/explorer/units/transport-ship) describes its role and passenger support.
