# What the AoE4 practice scenarios actually teach

18 December 2026 · [Live trainer](https://aoe4.tamimmuhammed.com/)

**Start with guided drills only when the inputs are unfamiliar.** The eight guided drills rehearse explicit commands. The sixteen scenarios run different scripts and grade different things. A player who knows every binding can still lose credit for stopping a raid in the wrong place.

This is a review of the live build's rules, prompts and scoring. I did not play the scenarios or measure player improvement. Times below are simulation seconds. Travel estimates assume straight lines and nominal speeds. Actual waves vary in size, route and speed.

## Why a good interception can fail

In [Switching between Sacred Sites](../src/sites_match.gd#L113), the counterattack targets the site with fewer nearby troops. That's a useful decision for the player. But the check for success only asks whether a monk is within 155 units of the site and two military units spend three consecutive seconds within 145 units of a marker on the approach.

The raiders start about 810 units from the site. The marker is 300 units out. At 72 units per second, the nominal trip to the marker center takes about **7.1 seconds**. Two guards already there can pass in **3 seconds**. Conversely, two guards who move up the road, turn the raiders back and stay there can miss the objective. Neither result depends on what happened to the raiders. The site itself is a sensible place to require a monk. The road marker should tell you where the threat is coming from.

There are three other reasons this can feel confusing.

- **Different clicks lead to different places.** The [objective list](../src/arena.gd#L451) takes you to the marker. The [raid alert](../src/match_run.gd#L107) points to the target. Here those are 300 units apart. The [hint setting](../src/arena.gd#L684) can also hide the troop and hold requirements along with the keys.
- **A clean run can include long idle periods.** [Shift queues five units](../src/practice.gd#L665). One early batch can meet the entire villager quota in Sacred Sites and Fighting on two fronts. The [results](../src/practice.gd#L411) show idle time, but [scenario mistakes](../src/match_run.gd#L140) count missed objectives. The quota doesn't measure repeated returns to production.
- **A finish time mixes different skills.** Waiting for a cue, selecting units, issuing an order, walking across the map and holding a point all advance the clock. A faster finish on a different map tells you little about whether your selection got faster. Use the same setup for comparisons, then a new one to check whether you can adapt.

## All sixteen scenarios

The [library](../src/library.gd#L6) supplies the player-facing goals. Each row compares that promise with the corresponding scoring code. The last column describes proposed changes, not features in the live build.

### Camera movement

| Scenario | What you can practice today | Where scoring falls short and what to change |
|---|---|---|
| [Switching between Sacred Sites](../src/sites_match.gd#L38) | Switching between two local forces, moving monks, recovering workers and responding to a weaker site being attacked. | You can use objective clicks throughout and finish without using a bookmark. Keep capture territorial, grade the actual raid, and report time to the first useful local order. Show bookmark use separately for players practising that shortcut. |
| [Fighting on two fronts](../src/army_match.gd#L64) | One of the better tests of attention. Overlapping fights, a home attack and a follow-up against a weaker front reward keeping separate forces available. | The [defense check](../src/army_match.gd#L179) accepts routing a wave nearby with the right responders, but a three-second hold alone also works. Track each front's response delay and how long the other front was left exposed. |
| [Scouting while producing](../src/scouting_match.gd#L28) | Both the scout and the camera have to be at the crossing for a second. Sending the scout and forgetting it won't pass. | Discovery starts the attack and its 18-second timer. An unseen attack starts later anyway. Schedule departure independently so earlier scouting buys preparation time. Measure warning time and the first defensive order. |

### Army control

| Scenario | What you can practice today | Where scoring falls short and what to change |
|---|---|---|
| [Managing control groups](../src/army_match.gd#L143) | Reorganising mixed and single-type groups under changing demands. | It checks exclusive group membership and position. You can form a group and never recall it. Add a surprise redirect after selection has changed. Record whether the correct group received the order and which units were accidentally pulled away. |
| [Controlling knights](../src/army_match.gd#L156) | Picking one injured rider out of a pack while directing healthy riders elsewhere. | Only the injured knight may occupy a particular recovery circle for 1.5 seconds. A safe withdrawal elsewhere fails. Measure time out of danger, whether healthy riders kept engaging and whether the wounded knight was sent straight back into danger. |
| [Adding reinforcements](../src/detachment_match.gd#L21) | Arrivals on two lanes are staggered by 3–5 seconds. A second wave responds to deployment. This is useful for practising mid-fight group changes. | All veterans and recruits must be in the assigned single-type group and in the ring for two seconds. A class-wide rebuild works while one veteran holding farther forward can invalidate the effort. Score recruit integration and their first useful order separately from veteran coverage. |
| [Protecting siege units](../src/detachment_match.gd#L110) | Splitting cavalry from spearmen and watching a moving convoy. Unguarded enemy contact already accumulates damage. | Riders follow moving engines, yet two knights have to hold a fixed circle for two seconds with the escort in place and engines clear. Passing forces the riders to withdraw. Use accumulated exposure, wave retreat and convoy progress so an effective interception anywhere counts. |
| [Splitting an army](../src/split_match.gd#L13) | **Best army decision exercise today.** Uneven force sizes and a follow-up on a weaker side reward keeping a reserve. | The first two objectives share a three-second check and pass or fail together. The last needs three simultaneous holds. Track each flank separately and report whether redirecting reserves exposed an existing front. |

### Economy and production

| Scenario | What you can practice today | Where scoring falls short and what to change |
|---|---|---|
| [Queuing units](../src/economy_match.gd#L52) | Switching production buildings and rallying reinforcements to different destinations. | One batch covers four or five of the possible four to six villagers. Three defensive positioning checks dominate the exercise. Grade idle gaps during interruptions and time from a request to the right queue starting. |
| [Managing two Town Centers](../src/production_match.gd#L29) | **Strong practice for cycling, rallying and splitting queues.** Each center must produce seven or eight villagers. A mill opens on the higher-output side. | Only idle villagers from the specified center at the destination count. Explain the origin requirement. Show idle seconds per center and distinguish a correct rally from manually fixing misdirected workers. |
| [Changing army composition](../src/production_match.gd#L102) | The next enemy force reacts to what you've trained and queued. Later you need a mixed response on two flanks. | The objective names the required answer, then checks exact types and numbers in circles. Show enemy composition first, put suggested counters in optional hints, and time the first useful queue change and the defense separately. |
| [Clearing a population block](../src/production_match.gd#L83) | Restarting two stalled queues by placing a house. The first objective gives 12 seconds. | Subsequent troop placements make the result noisy. Score time blocked and whether the next block was prevented. Offer a short repeat that ends after both queues recover. |
| [Moving villagers](../src/workers_match.gd#L10) | **Strong isolation.** Three crews lose their work in stages. You must find them, establish new camps and get all three working together. | Each move has a 31-second window. [Downtime](../src/practice.gd#L932) tracks interrupted jobs, missing ordinary depletion idle time. Count each displaced worker's idle seconds until reassignment and report excess walking separately. |

### Buildings and upgrades

| Scenario | What you can practice today | Where scoring falls short and what to change |
|---|---|---|
| [Placing buildings](../src/economy_match.gd#L189) | Selecting builders, switching menus and placing two different camps under a deadline. | An outpost plus an **idle** nearby worker forces a raid to withdraw. [Sheltered workers are excluded](../src/match_run.gd#L99). Garrisoning the only worker before the check can cost credit. Grade valid placement first, then worker safety and return to work. |
| [Researching upgrades](../src/economy_match.gd#L157) | Finding unit upgrades at different buildings and choosing armor or damage for a weaker line. | Previously completed upgrades count when the threat is revealed. Researching everything early can conceal slow decisions. Time the first relevant choice after the cue, and report already-correct preparation separately. |
| [Aging up](../src/economy_match.gd#L99) | Finding a landmark, placing it, switching back to production and preparing knights. | [Placing the landmark advances the age immediately](../src/practice.gd#L708), before builders arrive. The guided brief implies a construction period. Describe this as landmark placement and the next production order. Keep build-time management out of the score unless construction is simulated. |

## When guided drills help

These are the [eight guided scripts](../src/practice.gd#L225). They are useful for learning a binding or a sequence. They don't walk through the matching scenario. For instance, [guided production](../src/practice.gd#L678) credits a queued order and guided placement accepts a click within 78 units of the plot. Live scenarios can require finished units, travel and additional holds.

| Guided drill | Use it for | Next scenario to try |
|---|---|---|
| Switching between Sacred Sites | Save and recall camera positions, jump home and move a local monk. | Fighting on two fronts for switching attention. Use Sacred Sites specifically for monk placement. |
| Fighting on two fronts | Assign separate groups, spread archers, issue attack moves and queue a villager while away. | Splitting an army to practise holding a reserve. |
| Managing control groups | Set, add, remove and transfer members across groups. | Adding reinforcements to practise updating the group as new troops arrive. |
| Controlling knights | Isolate one rider, flank with the others, then regroup. | Controlling knights if individual selection is the goal. Treat the marked retreat point as a precision exercise. |
| Queuing units | Switch production buildings and issue single or batch orders. | Managing two Town Centers to practise returning to a queue under pressure. |
| Placing buildings | Find the right build menu and place a requested structure. | Clearing a population block for rapid house placement or Moving villagers for camps. |
| Researching upgrades | Find the correct production building and research key. | Researching upgrades for key recall. The result says little about strategic timing. |
| Aging up | Place landmarks and queue the next units. | Aging up for input sequencing only. |

**If you already know the keys**, start directly with Splitting an army or Managing two Town Centers. If group editing slows you down, do guided Managing control groups once, then Adding reinforcements. Repeat one setup to isolate an input and change the setup to test transfer. There is little benefit in memorising the interception circles.

## What I would fix first

1. **Make the raid determine success.** Start with Sacred Sites and siege escort. [The wave code](../src/match_run.gd#L107) already returns individual raider IDs and tracks withdrawal. Follow that wave until it withdraws, breaches the defense or the threat window closes. Define a breach by the protected target, such as interrupted capture, sustained unguarded siege contact or workers forced off a job. Give credit for a forward interception, and show recovery separately if a breach occurred. A timer expiring or the objective itself forcing withdrawal must never count as a successful interception.
2. **Separate the result from the inputs.** Always show the actual condition, even with key hints off. Record time from the cue to the first relevant order, then travel time to first effect, damage or lost work, and recovery time. Give credit for good pre-positioning. Record a hotkey only when practising that hotkey. A camera movement alone cannot prove when a player noticed danger.
3. **Let people repeat the difficult moment.** Offer a restart just before the counterattack with the same forces and camera position. Vary the approach on demand. Balance deadlines against actual spawn distance, movement speed and queue time. Compare player response on matched setups before tightening any timer.

**Checks for the first revision** — A forward interception with the monk safe should pass. An empty road marker occupied for three seconds while the same wave reaches the monk should fail. A protected convoy taking a different route should pass. A worker sheltered before contact should stay safe and earn recovery credit on returning to work. Two identical orders on short and long routes should yield the same input time and different travel times.
