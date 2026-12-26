# Scenario editor

Open [the trainer](https://aoe4.tamimmuhammed.com/) and choose **Scenarios**. If you plan to contribute a scenario to the library, follow the [authoring instructions](../AGENTS.md).

## Quick start

1. Choose **Edit scenario** to start with any built-in or saved setup, or **New scenario** to start empty. Editing a built-in saves a personal copy.
2. Name the scenario at the top. Set the opening camera and attempts under **Brief and camera**. Drag markers on the map, scroll to zoom and drag empty ground to pan.
3. Add units and buildings. Set control groups, health, arrival times and spawn radius. Give raiders a destination or two potential targets, then set speed, extra units and delay.
4. Add objectives. Pick the condition, target and time window. A group recall can require an order toward a specific front. For raid defense, set how many workers must be back at camp. Objectives can overlap or follow another objective. **Isolate this objective** turns the draft into a five-attempt exercise. Undo restores the longer version.
5. In the objective's **Guided steps**, choose **Add step**. Write a short instruction and use **Insert hotkey** to reference an action. Each player sees their own binding. Choose when to advance after a selection, an order, a command or the objective finishing. Each objective supports eight steps. Reorder or remove steps as needed. Leaving them empty enables automatic instructions. Scoring depends on the objective itself.
6. **Add view** saves an opening camera position in a slot. Moving a view updates a linked camera objective. Check any directions in your text after moving the view.
7. Choose **Test** to try one attempt with your own hotkeys. With **Vary setup** on, **New setup** previews the next variation. **Pause → Retry this setup** repeats the current one. Use **Brief and camera → Test set** to check the entire sequence. Exit or finish to return to the draft. Tests stay out of History. Save to **My scenarios** or use **Save a copy** to keep both versions.

## Examples

Choose **Live** combat. Under **Objectives**, select **Surround ranged troops** and choose enemy ranged infantry, or **Draw a charge into spears** and choose the friendly group that should draw the charge. The second rule also needs a friendly spear line and enemy cavalry.

For **Bring reinforcements to a group**, choose the incoming troops as the placement. Set the control group to the number already assigned to the front line. Choose a **Melee escort** to require a player-directed interception, and enable **Reinforcements must take no damage** to practise a clean crossing. The scoring follows the units as they move. The incoming troops must travel at least 60% of the initial gap, reach within two tiles of the front line and spend one second together after joining the group.

For attacks on two locations, place separate raids, give each one its own target and open both objectives at the same time. A direct attack objective can specify the attacking group and friendly units to keep alive. A worker protection objective can require a return to work. Save separate camera views if you want to practise switching between locations.

Choose **Live** combat, then **Brace against cavalry** or **Dodge a mangonel volley** as the success condition. On an advancing enemy placement, **Attack first** can prioritize villagers and traders, siege engines or ranged infantry. A mounted raid can ride past a distraction to reach its target. An empty camp or a target that escapes forces it to reassess locally.

## Configuration

New scenarios start in **Live** combat. Choose **Practice** under **Brief and camera** to use retreat-based scoring. Existing drills retain their original setting. In live combat, guards pursue threats near their post, workers run for shelter, and units and buildings can be destroyed. A direct attack follows the chosen target. Attack-move lets units choose their own opponents. Hover a defensive building to see its current range.

You can require a direct hit, name which placement must deliver it and choose a group that must survive. This makes a difference when, for example, the outpost has to shoot an archer while the miners survive. To score a disengagement, the squad must hit an enemy, get an order to leave, move at least 350 world units away and stay clear of enemy weapons for a second. The editor sets the required number of survivors.

Under **Brief and camera**, new Live scenarios use **Aim before firing** for ranged infantry and mangonels. Changing targets or moving before release interrupts aim. Existing scenarios without this option retain instant release. In **Units and buildings**, select a compatible enemy guard or raider to enable retreating between shots, moving around spears, pulling back injured troops or aiming at groups. See [attack timing](../research/mechanics-transfer.md) and [opponent behavior](../research/tactics.md) for the data and remaining differences.

The editor offers **AoE IV base times** for unit training. Built-ins keep four-second queues to fit the short objectives. University research takes 90 seconds with base times enabled. Other research takes four seconds. Check deadlines and raid timing when changing this option. For example, a crossbowman takes 22.5 seconds with base times enabled. Use **Gathering** for villagers who should already have a job. Guards must keep at least half their group within the assigned radius during the relevant objective, with a second to recover. See [each scenario's decision and scoring criteria](../research/scenario-difficulty.md).

Use **Brief and camera → Map → Water** for naval exercises. Try **Grouping warships** to select a fleet without civilian traffic, queue a galley at the dock and recall the fleet. The market trains traders. The siege tower is placement-only.

In **Brief and camera**, choose **Land and water** and use **Add water**. Drag across the editor map to draw a channel or inlet. Click a water entry to redraw or remove it, or change its bounds numerically. Overlap regions to form a continuous channel. Leave dry gaps for crossings. A corner contact alone cannot join two bodies of water. Place docks within 75 map units of the shore. Other buildings need at least 50 units of clearance.

See [simulation and limitations](simulation.md) for unit stats, attack timing and transport orders.

## Sharing

Use **Export file** for a backup or **Copy link** to share a draft. Open **New scenario → Import file** to import JSON. Shared links open the editor for review. A localhost link only works on machines serving the same app at that address.

Scenarios are stored in this browser on this site. Clearing site data removes them. Save a file before switching browsers. A version 1 file can have 32 placements, 120 total units and buildings including scheduled waves, 6 objectives and 1 to 20 attempts. Files are limited to 24 KB. Import checks the data and references. Test your timing and routes before sharing, since a valid scenario can still be impossible.
