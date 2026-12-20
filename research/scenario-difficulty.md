# Decisions in the 38 practice scenarios

Each row describes a choice the player can make and an observable outcome. The scenario gives a goal, with key instructions behind Hints. Saved hint preferences are respected. These are design checks and simulated inputs. They do not measure improvement in ranked games.

| Scenario | What the player has to notice or preserve |
| --- | --- |
| Sheltering villagers | Five miners work among soldiers. Save them before contact and leave the woodcutters at work. A mass evacuation disrupts the woodline. |
| Placing a house | Choose a single worker from an active crew, fit the house in a gap and get the builder to the site. The plot shifts between attempts. |
| Queuing five villagers | Identify the idle Town Center and preserve the other queue. Either building can be the idle one. |
| Stopping a raid | Cover the approach to the miners while keeping the outpost guarded. The angle and strength of the attack can change. |
| Adding archers to a group | Separate arriving archers from nearby infantry and preserve the four original group members. |
| Withdrawing a wounded knight | Read health across the formation. The set also tests two injuries, retreating from spears and attacking archers. |
| Switching camera views | Two saved positions keep their keys. The attacked site changes, then the player returns home. |
| Switching between Sacred Sites | Watch both captures, keep producing, recover mill workers and keep guards at the gold. The weaker site attracts a counterattack. |
| Scouting while producing | Find the scout in a mounted formation, check both crossings and keep the mill guard in position during raids. |
| Fighting on two fronts | Defend local positions, cover home and maintain production without pulling the outpost reserve away. |
| Managing control groups | Assemble the correct mix, recall it and send it toward the right threat. Leave the horsemen on guard. |
| Controlling knights | Extract an injured rider from a damaged formation. Send fit knights against archers and train replacements. |
| Adding reinforcements | Integrate two arrivals while other infantry occupy the rally area. Preserve veterans and the outpost guard. |
| Protecting siege units | Move two engines with an escort, intercept successive raids and leave crossbowmen at the workshop. |
| Splitting an army | Deploy appropriate troops to opposite flanks, then react to which side is weaker. An isolated defense still has another position to protect. |
| Grouping warships | Separate galleys from civilian boats, queue a galley at the dock, then recall the original warships and send them east. |
| Landing across a river | Board only the knights, keep spearmen on guard and land on the opposite bank. Ordering a normal move across the river stops at the bank. Landing on the near side earns no credit. |
| Raiding a mining camp | Choose an exposed miner, intercept the escape route and pull all four knights clear of the spearmen and Town Center. Escaping before hitting a target fails. |
| Focusing siege behind infantry | Use horsemen to hit the mangonel before its next volley. Pull the crossbowmen away from advancing infantry. Losing a crossbowman fails the attempt. |
| Defending miners with an outpost | Shelter the five workers, target the archer with the outpost and send the workers back. Empty towers cannot fire. Leaving workers inside loses the recovery objective. |
| Splitting ranged fire | Focus the knight with crossbows and the spearman with archers while keeping both rams alive. Each enemy must take a direct hit from the correct group. |
| Stopping a cavalry charge | Intercept knights heading for traders. Move spears into the lane and stop in time to brace. Riders ignore distractions on the way in. At least one intercepted charge is required. |
| Dodging a mangonel volley | Move the threatened group after release and clear all three blast areas. Moving early or simply ordering a safe unit away cannot earn credit. |
| Moving between volleys | Three of four archers must each fire three times at melee troops with a real retreat between releases. Attacking a building, firing once with a large group or shuffling sideways does not earn a streak. |
| Pulling a wounded knight back to a monk | Select one injured rider, leave the front and regain 10 HP. Keep the healthy riders close to their posts despite the retreating enemy crossbowman. |
| Switching targets between shots | Focus the two horsemen with the same handcannoneers. Prioritize the first arrival and switch during reload. A nearby infantry screen draws automatic fire. Both traders must survive. |
| Surrounding archers | Split the mounted units before issuing two attacks. The scorer checks attack origins and contact angles to reject a frontal chase where collision alone splits the attackers. |
| Baiting a cavalry charge | Let a knight commit to the exposed archers, then retreat through a commanded spear line. The same knight must be intercepted. An unrelated brace earns nothing. |
| Defending two camps at once | Miners must escape and return to work. Crossbows at the other camp must land a direct hit on the raiding knight and keep the woodcutters alive. |
| Covering reinforcements | Move a spear screen into the path of the knight. Keep incoming archers unharmed as they join the original archer group. A remote group edit or automatic interception alone cannot pass. |
| Queuing units | Produce defenders at home and at a distant site while the villager queue keeps running. A rally only matters if the troops arrive and fight. |
| Managing two Town Centers | Maintain two separate rallies, redirect one building and preserve staffing at the first destination. |
| Changing army composition | Read successive waves and switch production. The counters must hit at least half the assigned wave. Single encounters also vary heavy and ranged opponents. |
| Clearing a population block | Free stalled queues and anticipate the next block. Isolated training attempts retain the housing problem. |
| Moving villagers | Identify woodcutters, miners and farmers among troops, move each crew and get them gathering again. Leave unrelated workers on task. |
| Placing buildings | Use one builder per camp, work around occupied ground and restore the economy after attacks. |
| Researching upgrades | Match armor to the threat and weapons to the army. Isolated upgrade attempts can change the relevant unit type. |
| Aging up | Get builders to both landmarks while keeping production and a defense running. A placed blueprint alone cannot complete a landmark. |

## What still limits the difficulty

A repeated fixed layout can be memorized by design. A guard objective checks whether at least half the designated group stays close to its post, with one second to correct a mistake. It does not grade the tactical quality of every formation. Raiders pursue locally. In Practice combat they break off at a health threshold. In Live combat they can die. A successful run tests selection and timing under these rules. It cannot establish that the same choice wins a full AoE IV battle.

## Field exercise checks

All 14 Live exercises were created and exported in the browser editor. Each has a short opening that can be repeated. A player can learn a particular sequence on the original map, then try the same decisions with the sides reversed.

| Check | Result | What it tells us |
| --- | --- | --- |
| Play through the editor in Chromium with normal clicks and keys | All 14 passed | A player can complete each objective through the visible controls. |
| Run each solution against 60 seeds, cycling the first three attempt numbers | All 840 passed, including 32 mirrored attempts per exercise | The tested variations are solvable. Seeds can repeat the same layout. The solver reads the targets and reacts to events. |
| Replay the original clicks, key commands and waits | All 14 passed on the original layout with seed 7. None of the 448 mirrored attempts passed. | The recorded solutions depend on position. Other shortcuts may still exist. |
| Leave the full exercises and their isolated objectives idle | No objectives earned | Automatic combat alone did not earn credit in those tests. |

The replay check in `tests/test_input_replay.gd` uses the game's screen projection and hit testing. The browser check in `tools/check-web.cjs --field` plays through the editor's Test button. The two checks measure different things. A lance strike now lands sooner. The browser check begins retreat immediately after contact and gives a second move order farther from the pursuers. The scoring rule still requires all four riders to remain clear of threats for one second.

### Reproducing the variation audit

Run `.tools/godot --headless -s tests/test_input_replay.gd -- --variations`. Each exercise gets 60 seeded attempts. One solver reads the new setup, while the other repeats the screen clicks, commands and waits recorded on the original layout. The first attempt in each three-attempt cycle keeps the authored layout. The other two can change sides, placements and timing. Fixed inputs will win some runs. A consistent win on a reversed approach would suggest a scoring problem.

In **Stopping a cavalry charge**, the spearmen used to cross the reversed charge lane on the way to the original intercept point. That let unchanged inputs win 14 of 32 mirrored runs. Starting the spearmen below the trade route reduced that to 0 of 32. Holding at spawn failed in all 60 runs. The regular replay test includes seed 6479, which exposed the old shortcut. The longer audit now fails if a recorded solution succeeds on any mirrored layout.

These are training criteria. The surrounding exercise uses two seconds between hits and at least 120 degrees between contact directions. Charge bait requires the target to retreat at least half a tile after the charge starts. An assigned reinforcement escort must hit an enemy soldier within five tiles of the reinforcements after receiving an order. These thresholds grade the practice actions. They do not represent additional combat restrictions in AoE IV. For the charge model and its approximations, see [Cavalry charges and spear screens](charge.md).

For a player test, start with **Raiding a mining camp**. Try three attempts on the same map and three with variation. Compare how often the miner dies and how often all four knights get out. If the first number improves and the second stays low, isolate the withdrawal. For **Splitting ranged fire**, check whether the correct groups hit both targets before the rams die. A faster first selection alone is a poor measure of either skill.
