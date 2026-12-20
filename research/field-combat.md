# Combat and support

## Audit

The old sparring model kept units above 12% health and sent raiders home below 65%. Workers could only belong to the player. A single objective simulated tower damage and the rest of the map had no defensive fire. Rams could move but could not damage structures. Pressing a hotkey could produce an order without testing its outcome.

Use **Live combat** when preserving troops, destroying a target, or escaping after a raid matters. Existing sparring exercises keep their retry-friendly damage rules. Both modes now run defensive fire, garrison controls, healing and repairs independently of any objective. Seed-only historical replays retain the previous defensive behavior.

## Building coverage

The editor supports 18 building types. The most important distinction for raiding is whether a building can fire when empty. A second distinction is whether a worker can deliver the resource they are carrying.

| Building | What works in the trainer | Remaining limits |
| --- | --- | --- |
| Town Center | Train villagers and scouts, accept loads, shelter workers, direct fire and return workers to jobs. The capital can fire when empty. | A secondary Town Center needs occupants to shoot. There is no shared resource bank. |
| Outpost | Shelter, directed fire while occupied, release workers or empty the building. | No emplacement research. An enemy starting crew is a count. |
| Keep | Fire while empty, prioritize targets and add garrison fire. | No faction-specific weapons or production. |
| Dock | Queue ships, shelter fishing boats and repair nearby friendly vessels. | Boats have no fishing or trading income. |
| Farm | Assign a reachable villager, reject double assignment and resume after shelter. | Uses a short work route. |
| Mill, lumber camp, mining camp | Receive food, wood and ore respectively. Workers can deposit a load and go back to their old job. | No depletion, upgrades to gather rates or resource spending. |
| Barracks, stable, archery range | Train infantry, cavalry and ranged units, distribute batches across selected queues, set rallies and practice upgrade keys. | Generic unit profiles do not reproduce each age and civilization's technology tree. |
| Siege workshop | Train rams, springalds, mangonels, trebuchets, bombards, culverins and ribauldequins. Villagers can repair damaged engines. | Siege towers are placement-only. No climbing or siege deployment delay. |
| Monastery | Train monks and direct healing. | No full relic economy. |
| Market | Train traders. | No trade income or prices. |
| House | Increase population capacity in population-block exercises. | Other scenarios omit the cap. |
| Blacksmith | Queue the four melee and ranged damage and armor upgrades. Combat applies a single bonus for each researched category. | No stacked tiers. |
| University | Research the four upgrades below, including effects on future units. | Generic roster and no age gating. |
| Landmark | Practice choosing, placing and dispatching builders for an age-up. | Generic landmarks have no special weapon or civilization abilities. |

## Decisions to practice

| Situation | What the player can do | Consequence to check |
| --- | --- | --- |
| The enemy has workers near an empty outpost | Focus a worker, retarget if they get inside, then withdraw | Workers reserve spots as they flee. Only occupants who have arrived add arrows. |
| Enemy siege is behind a screen | Right-click the siege, then Shift-order a withdrawal | A deliberate hit counts for a focus objective. Attack move, incidental splash and walking through a location cannot substitute for it. |
| A raid is about to start | Focus the incoming unit during the warning | The squad approaches range and waits to fire. The order survives the countdown. |
| A building is firing at the wrong unit | Select it and right-click the preferred target | Its next shot prioritizes the target while it is in range. |
| Workers and troops need protection | Use F to garrison, then D on a selected building to resume work or F to release everyone | D leaves soldiers inside. A destroyed building ejects surviving occupants and releases reservations. |
| A structure or siege engine takes damage | Right-click it with villagers or use Z | Repairs start in reach. F explicitly chooses shelter in a damaged tower. |
| A wounded unit needs help | Right-click it with a monk or use Q. Toggle automatic healing with R. | Healing slows while the unit is fighting or taking fire. Moving away interrupts manual healing. |

Keys in this table are trainer defaults. The bindings also resolve the corresponding grid slots and named game-profile commands.

## Sources and limits

- The pinned [AoE4 World data](https://github.com/aoe4world/data/tree/4152ba70724e8561c919032e6f0d3c5fbbd26c59) supplies movement, attacks, armor, classes, capacity and the keep bow. The trainer uses a generic roster. One tile spans 128 world units. Each side's first Town Center is its capital.
- The official [9.1.109 update](https://www.ageofempires.com/news/age-of-empires-iv-update-9-1-109/) describes Town Bell, Seek Shelter and the return-to-work behavior. [Patch 9.2.628](https://www.ageofempires.com/news/age-of-empires-iv-patch-9-2-628/) distinguishes capital and other Town Centers. [Player reports on towers](https://www.reddit.com/r/aoe4/comments/1ec2fd8/) and [keep garrison behavior](https://forums.ageofempires.com/t/garrisoned-units-in-keeps/209674) informed the supplementary arrows missing from the data. These values are estimates. Capital Town Centers and keeps cover eight tiles. Occupied outposts and secondary Town Centers cover six. A generic landmark uses secondary Town Center durability and has no special weapon. Preplaced enemy outpost defenders are a fixed crew count with no deployable units.
- [Patch 8.2.218](https://www.ageofempires.com/news/age-of-empires-iv-patch-8-2-218/) gives the base building repair rate and describes diminishing returns. [Season Two](https://www.ageofempires.com/news/age-of-empires-iv-update-17718/) and [Season Ten](https://www.ageofempires.com/news/age-of-empires-iv-season-ten-update-13-0-4178/) inform the siege rate. The first villager restores 25 HP/s to a building or 4 HP/s to siege. The trainer estimates the extra contribution from each additional worker and charges no resources.
- [Season Four](https://www.ageofempires.com/news/ageiv_seasonfour_update_60878/) halves monk healing in combat. [Update 16.1.9737](https://www.ageofempires.com/news/age-of-empires-iv-update-16-1-9737-and-yue-feis-legacy-dlc-release-preview/) includes units taking fire. The trainer uses a four-tile range, a three-second combat window and an estimated [7 HP/s base rate](https://www.reddit.com/r/aoe4/comments/q8q9k1/).
- Live mangonels and aimed infantry resolve damage on impact. See [weapon timing](mechanics-transfer.md) for ranged behavior and [siege deployment](siege-timing.md) for packing and movement. Splash radius, target choice, local pursuit, worker escape and timing are trainer approximations. Workers notice nearby threats or incoming hits, seek reachable shelter, and return after danger passes. The enemy has no resource economy, build order or strategic planner. Emplacement research, faction-specific landmarks and dodging ordinary arrows remain outside this model.

## University

Four upgrades use the English reference entries in the [pinned technology data](https://github.com/aoe4world/data/blob/4152ba70724e8561c919032e6f0d3c5fbbd26c59/technologies/all.json). The sample game profile assigns these keys under `university`. The trainer resolves custom grid and named bindings.

| Default | Research | Effect on friendly units and buildings |
| --- | --- | --- |
| Q | [Elite Army Tactics](https://aoe4world.com/explorer/civs/english/technologies/elite-army-tactics) | Melee infantry gain 15% health and 15% base melee damage. |
| E | [Biology](https://aoe4world.com/explorer/civs/english/technologies/biology) | Cavalry gain 25% health. |
| R | [Siege Works](https://aoe4world.com/explorer/civs/english/technologies/siege-works) | Siege engines gain 20% health. |
| S | [Court Architects](https://aoe4world.com/explorer/civs/english/technologies/court-architects) | Buildings gain 30% health. |

Each upgrade takes 90 seconds with match timing or four seconds with practice timing. Multiple Universities can work on different upgrades at once. Canceling research removes its progress. A completed upgrade applies to existing and newly created units until the round resets, even if the University falls.

The trainer preserves a wounded unit’s remaining health percentage and rounds upgraded stats to the nearest whole point. Elite Army Tactics increases base weapon damage before bonus damage and armor. The simulation skips resource costs and age prerequisites for research at an existing University. `.tools/godot --headless -s tests/test_university.gd` checks both profile layouts, queue cancellation, research timing, objective scoring and combat effects.

## Verification

Run `.tools/godot --headless -s tests/test_combat.gd` from the repository root. The tests use isolated unit fixtures, including an interrupted escape, a blocked shore, a packed charge, direct targeting through a warning, friendly support and both grid and named profiles when the sample profile is available. Browser scenario checks exercise the editor exports separately.
