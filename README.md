# aoe4-trainer

Practise the few seconds that are hard to repeat in a match. Bring your AoE4 hotkeys, isolate one action, then change the approach or timing and see if you can still do it. The trainer runs in a desktop browser without an account or game installation.

The [scenario editor](#creating-and-repeating-scenarios) is the same tool used to build every exercise in the library. When an exercise rewards a move that would fail in AoE4, that is a bug worth reporting. Include the scenario, setup, commands and observed outcome. Keep profiles and personal settings private.

## Browser

Open [the trainer](https://aoe4.tamimmuhammed.com/) in a desktop browser with WebGL 2 enabled. To try an existing local build, run `python3 tools/serve-web.py` and open [the local trainer](http://127.0.0.1:8060/). Opening the HTML file directly from disk will fail.

On your first visit you can find game files, adjust edge scrolling and control groups, and choose a drill while the game downloads. Reopen setup from **Settings → Find game files**. Leave **Choose later** selected to open the library. The bottom button shows whether you’ll keep your hotkeys, import a profile or review settings. On later visits the library opens automatically unless you interact with setup.

1. Use the default hotkeys or choose **Controls → Import hotkeys** to load an AoE IV profile.
2. Click the fullscreen icon at the top right and allow keyboard access if prompted. The browser's own fullscreen shortcut does not request keyboard access.
3. Check your binds on **Controls → Find by key** before starting a drill. With limited keyboard access the browser may switch tabs on Ctrl+1 or close a tab on Ctrl+W. Use a Chromium browser for control-group practice. Operating-system shortcuts can still take priority.
4. Hold Escape to exit locked fullscreen in Chrome. You can also click **Pause** and use the fullscreen control at the bottom of the menu. Fullscreen always starts off after a page reload.

The browser processes the file locally. Your active profile, settings and completed runs stay in this browser's site storage. Clearing site data or ending a private session can remove them. Different browsers, ports and host names have separate histories.

## Find your game files

Click **Choose AoE IV folder** and select **Documents → My Games → Age of Empires IV**. Setup reports which files it found. **No files selected** means nothing is queued for import. A browser requires you to grant access to a folder first. The finder checks the selected folder and common Documents, OneDrive and Steam Proton paths below it. It looks for `keyBindingProfiles/*.rkp`, `configuration_system.lua` and `Users/<ID>/configuration_user.lua`. If several profiles appear, choose one or explicitly keep your existing or default hotkeys. Settings default to the system file when both types are present. Review the proposed changes before applying. The supported fields are listed below.

If your browser asks to upload a folder, select just the AoE IV folder, or use **Choose .rkp or .lua files** to select individual files. Files are processed locally. You can drag files onto setup. The app discards the file references after setup and keeps only the imported preferences and bindings. Older imports need a fresh import to populate newly supported hotkeys.

## Set up your controls

1. Use the default hotkeys or open **Controls → Import hotkeys**. If you have a copy of the game's Documents folder, look in `My Games/Age of Empires IV/keyBindingProfiles`.
2. Select **Find by key** and press a shortcut to see its actions. **Unassigned** lists actions with no hotkey. **Conflicts** shows shared shortcuts. In **Settings → Match keys by**, choose **Position** for the physical key or **Character** for the character it produces.
3. Click any key slot to rebind it locally. Set **Double tap** before recording a repeated press. To change a modifier combination, hold all modifiers, then press the final key. The app keeps one active profile copy. Importing another file or restoring the default keys replaces that copy. The original file stays untouched.
4. Check **Settings** separately for exclusive control groups, the double-tap interval, selection behavior, camera speed, zoom and drag direction. Those preferences are independent of the profile.
5. Choose a drill and open **Edit drill keys** for the shortcuts used in its hints. An unbound action can often be done via the command buttons or mouse selection. A task requiring a specific group command may need a local assignment.

The importer reads the active Grid or Fully Remappable section. It supports a subset of common commands and shared Grid slots. In a conflict, a matching command in the active selection or menu has priority, followed by the first matching global command. Explicit Shift shortcuts take priority over batching. Check conflicts before relying on the trainer for a particular setup.

## Practice

**Scenarios** use the game speed in Settings. The original 16 scenarios wait for the first action on a single attempt. Unguided repeated attempts start immediately. Guided attempts and editor tests wait for the first action when there is an opening objective. Multiple objectives run at once. Each has its own deadline and progress bar. Press Space to jump to the most recent attack. Press again within 2.5 seconds while centered to cycle up to six recent contacts. The minimap marks new attacks. If no recent attack remains, Space centers the current objective. Click an objective to center its exact location, even when a fight has moved away from it. The gold ring marks the focused area. Smaller white rings on the minimap show other active locations.

Orders take time. Queue goals check the queue immediately. Training goals count completed units. You can prepare a response in advance, rally new units directly to a threatened position, or switch to another front while troops move. A missed objective costs a point and play continues. Pause stops all clocks. The results timeline uses one clock for all objectives. The thick line marks the time available and a green dot marks completion. Missed objectives show a red dot at the deadline.

The practice screen has 38 editable scenarios and eight guided drills. Click a section heading to fold or expand it. Scroll over the list, drag the scrollbar or use Page Up and Page Down. The arrow keys select a drill, Home and End jump to the first and last drill, and Tab switches modes.

Choose **Start guided** beside Hotkeys for help with any built-in or saved scenario. Read the first cue before starting the timer. Prompts change as you select units, issue orders and open menus. The highlighted command uses your current profile. **Hints** switches this help on or off mid-run. The eight original **Guided drills** teach basic controls separately without deadlines.

For example, in **Sheltering villagers**, clear the guards with your idle military shortcut and a move order. Box-select the five miners, then seek shelter or target the Town Center. You can skip moving the guards if you can already select the correct workers. A broad worker shortcut could also pick up the woodcutters.

The map and starting unit counts come from the setup you will play. **New setup** rolls another scenario before you start. Some objectives unlock when you complete an earlier one. Press Enter to start. From results, press Enter to retry the same setup, N for a new one or Escape to return to practice.

The exit icon at the upper left takes you straight back to the drill list. Unfinished attempts stay out of History.

Selection and movement use your normal pointer. A move order briefly pulses at its destination. The pointer changes to crossed swords for a targeted attack, a crosshair for attack-move, a route for patrol, a hammer for construction, a flag for a rally point and a house with an arrow for shelter.

With nothing selected, the bottom bar offers selection shortcuts for the units on this map. Saved camera views and relevant camera commands appear when available. Camera hotkeys still work even with a unit selected.

The command panel keeps the positions of the original grid slots. Each command displays your current binding. Click the Objectives header to collapse the list to the current goal and its deadline. Click again to expand it.

### Camera

Hold the pointer just inside the battlefield edge for 75 ms to pan. The top band begins below the top bar. To pan diagonally up and left, hold the pointer near the left edge just below Objectives or in the exposed corner above it. The upper-right edge follows the control groups. The lower band sits above the command panel and follows the production queue and minimap. Hold the pointer just above and to the left of the minimap to pan diagonally down and right. The controls themselves do not trigger a pan. The practice bindings also let you hold the arrow keys or drag with the middle mouse button. Imported profiles can change or remove these bindings. You can check them in **Controls → Camera**.

Text starts at 90%. **Settings → Interface → Text size** offers 80% to 100% in 5% steps. Your browser remembers your choice. The menu header, icons and row spacing follow the text size. Smaller sizes show more scenarios, hotkeys and runs at once. The battlefield and camera zoom stay fixed. **Settings → Camera** controls pan speed and edge scrolling. Edge scrolling starts enabled at 128 canvas units. You can adjust the width from 4 to 128. Existing profiles saved with the previous default of 64 move to 128 once. Other widths stay unchanged. You can choose 64 again and the browser will remember it. Edge scrolling and keyboard panning both start at 850 units per second. The old pan speed initializes both the keyboard and edge speeds. Drag pan speed is a percentage of pointer travel.

### Import AoE IV settings

Choose **Settings → Import AoE IV settings**. Open `configuration_system.lua` from `Documents/My Games/Age of Empires IV`. Review the changed values and choose **Apply** or **Cancel**. The reader accepts named settings in literal tables and never executes Lua. Only supported values are saved in this browser. Your original file and hotkeys stay unchanged.

The current mappings cover drag speed and direction, the wheel zoom step and selection box opacity. The zoom step approximates the game's wheel multiplier using the trainer's 12% baseline. Edge width and keyboard and edge speeds remain manual. See the [settings audit](research/settings-audit.md) for details about the other settings and camera behavior.

**When cycling units** determines whether unit shortcuts select, center or follow. **When selecting production buildings** independently controls whether selecting a building moves the camera. **Minimap size** offers 100%, 125% and 150%. Alt+M cycles sizes with default hotkeys. **Health bars** can be contextual, always visible or hidden. The wounded-knight cue stays visible. Military-wide selection leaves regular scouts on their route. Alt+/ selects the next idle scout.

### Raids and recovery

Select villagers and press G to seek the nearest shelter, or F then left-click a friendly Town Center, outpost or keep to choose one. Right-clicking a Town Center sends workers carrying resources to drop them off. Empty-handed villagers can enter directly when **Right-click to garrison** is enabled. The simulator treats gathering workers as carrying a load until they deliver it, without tracking individual resource quantities. Shift queues orders after the current move. Select a Town Center and press R to ring the Town Bell. Shift+G sends sheltered workers back to their previous jobs. Imported hotkeys may differ. A raid can interrupt a work route. In the Sacred Sites home defense, hold the camp with guards and get two workers back on the job. Villager downtime counts the combined seconds workers spend interrupted, seeking shelter, sheltered or returning. Nearby enemies can pursue an exposed wounded rider for a limited distance before resuming their route.

### Global production queue

Active buildings appear above the command panel even when you move the camera or select an army. Each tile shows the current unit or research, its progress and the number waiting behind it. Hover for details. Click to select the building remotely, then use its normal shortcuts. Double-click to move the camera to that building. Ctrl-click to remove the last item queued at that producer while keeping the camera and selection in place. When a Town Center finishes its queue, the tile stays visible and reads **Idle**. **Blocked** means a completed unit needs population space. The page button appears when the queues no longer fit on one row. To hide the tiles, turn off **Global production queue** in Settings.

### Creating and repeating scenarios

Pick any scenario and choose **1, 3, 5, 10 or 20 attempts** before pressing Enter. Each attempt resets the battlefield, queues, selection and groups. Where the design allows variation, use **Same setup** to repeat the same opening or **Vary setup** to change it. With variation enabled, later attempts can switch fronts, routes, unit types or camera destinations. The author controls the variation under **Brief and camera**.

To practise one part of a longer scenario, finish a single attempt and choose **Repeat ×5** beside the objective in results. For example, choose **Stop the counterattack** in **Switching between Sacred Sites** to skip straight to the attack. This reconstructs the objective from the scenario definition. It can restore prerequisite groups and buildings, but won't replay the exact positions, injuries or queues from your previous attempt.

Choose **Retest full scenario** after the five attempts. The full scenario returns with hints off and a different setup when the design supports one. The comparison uses the same objective in both runs and shows any change in speed or hints. A retest measures this exercise. Try again the next day to see what stuck.

- **Camera** measures when the view first came within 400 map units of the objective after its cue. It cannot tell when you noticed the threat. A minimap dispatch can succeed without a camera time.
- **Response** measures time from the cue to the order that counted. When intercepting, the responding unit has to hit that wave. An unrelated early click gets no time credit. A pre-positioned guard may win without a timed response.
- **Corrections** counts detected errors such as sending a group the wrong way or leaving a recruit out. You can still complete an objective after correcting it. The median uses only clean attempts with a timed response.
- **Finished** includes travel or combat time. In the full run's objective table, completion times use the scenario clock.

In **Withdrawing a wounded knight**, try five varied attempts. After the initial withdrawal, look for one or two injured knights. When everyone is healthy, disengage from spearmen or send your knights against archers. Choose **Same setup** to rehearse just the initial pull.

1. Choose **Edit scenario** to start with any built-in or saved setup, or **New scenario** to start empty. Editing a built-in saves a personal copy.
2. Name the scenario at the top. Set the opening camera and attempts under **Brief and camera**. Drag markers on the map, scroll to zoom and drag empty ground to pan.
3. Add units and buildings. Set control groups, health, arrival times and spawn radius. Give raiders a destination or two potential targets, then set speed, extra units and delay.
4. Add objectives. Pick the condition, target and time window. A group recall can require an order toward a specific front. For raid defense, set how many workers must be back at camp. Objectives can overlap or follow another objective. **Isolate this objective** turns the draft into a five-attempt exercise. Undo restores the longer version.
5. In the objective's **Guided steps**, choose **Add step**. Write a short instruction and use **Insert hotkey** to reference an action. Each player sees their own binding. Choose when to advance after a selection, an order, a command or the objective finishing. Each objective supports eight steps. Reorder or remove steps as needed. Leaving them empty enables automatic instructions. Scoring depends on the objective itself.
6. **Add view** saves an opening camera position in a slot. Moving a view updates a linked camera objective. Check any directions in your text after moving the view.
7. Choose **Test** to try one attempt with your own hotkeys. With **Vary setup** on, **New setup** previews the next variation. **Pause → Retry this setup** repeats the current one. Use **Brief and camera → Test set** to check the entire sequence. Exit or finish to return to the draft. Tests stay out of History. Save to **My scenarios** or use **Save a copy** to keep both versions.
8. Use **Export file** for a backup or **Copy link** to share a draft. Open **New scenario → Import file** to import JSON. Shared links open the editor for review. A localhost link only works on machines serving the same app at that address.

Scenarios are stored in this browser on this site. Clearing site data removes them. Save a file before switching browsers. A version 1 file can have 32 placements, 120 total units and buildings including scheduled waves, 6 objectives and 1–20 attempts. Files are limited to 24 KB. Import checks the data and references. Test your timing and routes before sharing, since a valid scenario can still be impossible.

### Built-in scenarios

| Section | What to practise |
| --- | --- |
| Single actions | Withdraw a wounded knight, stop a raid, add archers to a group, queue five villagers, switch camera views, shelter villagers or place a house. |
| Camera movement | Switch between Sacred Sites, fight on two fronts or scout while producing. |
| Army control | Manage control groups, control knights, add reinforcements, protect siege, split an army, group warships, land troops, raid a camp, protect crossbows, aim an outpost, split ranged fire, stop a charge or dodge a volley. |
| Economy and production | Queue units, run two Town Centers, change army composition, clear a population block or move villagers to new camps. |
| Buildings and upgrades | Place buildings, research upgrades or age up. |

Stop a raid by engaging the attackers anywhere along the route and forcing them to retreat before they break through. A move into the marker alone earns no credit. Some raids choose the less defended of two targets when they spawn. Capturing a site still requires a unit to hold the site itself.

Shift batches are distributed one unit at a time to the shortest queue. Right-click to set a rally point for future arrivals. Cycle individual Town Centers to give them different rallies. Sustained villager training starts with food for five villagers per starting Town Center. Another villager per Town Center becomes affordable every four simulation seconds. Cancellations refund that allowance. When other objectives run alongside production, keep the queues going through the last fight even after reaching the quota. The idle limit applies separately to each Town Center. This is a simplified economy. The short batch exercise has no food limit.

**New setup** rolls a new seed. The author chooses which placements and waves vary. **Retry same setup** in results or history reuses the saved seed and design. The enemy can still react differently to new orders. Your current hotkeys and settings apply.

**Guided** lets you isolate the underlying commands without a deadline. It retains the original drills with step-by-step feedback. Its best times are separate from full-score Scenario times.

**Free practice** has no steps or score. Use the minimap to reach the two sites. Left-click to move the camera or right-click to order selected units. Drag a box for group selection. Double-click a unit to select matching units in view. Ctrl-click a unit type in the bottom bar to keep that type, Shift-click to remove it. Right-click to cancel a pending order. Escape cancels, deselects, then pauses. Pause also has an on-screen button.

With the built-in keys, select your spearmen with Ctrl+X and assign them to group 1 with Ctrl+1. Select archers with Ctrl+V, then use Shift+1 to add them. Select the spearmen again and press Ctrl+Alt+1 to remove them. Press 1 to select the remaining archers, or tap it twice to center the camera. Ctrl+Shift+3 moves the selection to group 3 and removes its other group memberships. Check your imported keys before using this sequence.

Only finished runs enter history. Best times require a full score at 100% speed. A key with no command in context is counted separately.

## Unit stats and scenario difficulty

The trainer uses a pinned [AoE4 World dataset](https://github.com/aoe4world/data/tree/4152ba70724e8561c919032e6f0d3c5fbbd26c59) from patch 17.1.12388. This community project extracts stats from the game files. Run `python3 tools/import_stats.py` to regenerate `src/aoe_stats.gd`. The browser uses the bundled table offline once loaded. The source and civilization fields identify the base unit behind each entry. For example, the generic knight uses England's Castle Age knight and the crossbowman uses the Abbasid version. This mixed roster uses standard Castle Age units where available, plus earlier basic units and the Imperial handcannoneer.

At 100% game speed one tile is 128 world units. Both armies use the same base movement, hit points, armor, weapon damage, class bonuses and attack intervals. A veteran spearman hits a knight for 28 HP after the cavalry bonus and melee armor. Ranged reach is measured from the unit center. Melee reach adds a 20-unit allowance for bodies. Reaction time comes from spawn distance and the warning before an advance. An explicit custom raid speed overrides movement in world units per second. Zero uses the unit's base speed. Saved pre-editor runs without a scenario definition retain their older timing and combat rules.

The editor offers **AoE IV base times** for unit training. Built-ins keep four-second queues to fit the short objectives. University research takes 90 seconds with base times enabled. Other research takes four seconds. Check deadlines and raid timing when changing this option. For example, a crossbowman takes 22.5 seconds with base times enabled. Use **Gathering** for villagers who should already have a job. Guards must keep at least half their group within the assigned radius during the relevant objective, with a second to recover. See [each scenario's decision and scoring criteria](research/scenario-difficulty.md).

### Unit roster

The editor has 26 mobile unit types and 18 buildings. It uses one representative per role. The [AoE4 World Explorer](https://www.aoe4world.com/explorer/civs/english/units) shows examples of the classes. The combined practice roster spans several civilizations.

| Role | Units |
| --- | --- |
| Economy and religion | Villager, trader, monk |
| Infantry | Spearman, man-at-arms, archer, crossbowman, handcannoneer |
| Cavalry | Scout, horseman, knight |
| Siege | Battering ram, siege tower, springald, mangonel, trebuchet, bombard, culverin, ribauldequin |
| Ships | Fishing boat, trade ship, transport ship, galley, hulk, carrack, demolition ship |

Use **Brief and camera → Map → Water** for naval exercises. Try **Grouping warships** to select a fleet without civilian traffic, queue a galley at the dock and recall the fleet. The market trains traders. The siege tower is placement-only.

### Mixed maps and transport

In **Brief and camera**, choose **Land and water** and use **Add water**. Drag across the editor map to draw a channel or inlet. Click a water entry to redraw or remove it, or change its bounds numerically. Overlap regions to form a continuous channel. Leave dry gaps for crossings. A corner contact alone cannot join two bodies of water. Place docks within 75 map units of the shore. Other buildings need at least 50 units of clearance.

Troops route around lakes and vessels follow connected waterways. To cross a river, select the troops and right-click a friendly transport. The ship and passengers meet on the bank. The transport holds 16 units. Select the ship, press **Unload** (F by default), then left-click land on the destination side. A crossing objective checks where the passengers actually came ashore. After landing, use the original control group to select the troops again. Losing the ship also loses the passengers.

A dock shelters up to three fishing boats. Damaged ships near a friendly dock recover 3 HP per second. The trainer uses a five-tile radius and overlapping docks give a single repair bonus. The [Season Three update](https://www.ageofempires.com/news/age_of_empires_iv_update_24916_season3/) describes the repair rate. [AoE4 World’s transport reference](https://www.aoe4world.com/explorer/units/transport-ship) describes its role and passenger support.

### Live combat

New scenarios start in **Live** combat. Choose **Practice** under **Brief and camera** to use retreat-based scoring. Existing drills retain their original setting. In live combat, guards pursue threats near their post, workers run for shelter, and units and buildings can be destroyed. A direct attack follows the chosen target. Attack-move lets units choose their own opponents. Hover a defensive building to see its current range.

You can require a direct hit, name which placement must deliver it and choose a group that must survive. This makes a difference when, for example, the outpost has to shoot an archer while the miners survive. To score a disengagement, the squad must hit an enemy, get an order to leave, move at least 350 world units away and stay clear of enemy weapons for a second. The editor sets the required number of survivors.

- Capital Town Centers and keeps fire on their own. Secondary Town Centers and outposts need defenders inside. Right-click an enemy to direct defensive fire. D resumes local workers’ jobs and F unloads everyone.
- Right-click a damaged friendly building or siege engine with villagers to repair it. Use F to explicitly garrison in a damaged building. Monks heal nearby allies or a chosen target.
- Right-click a farm to assign one villager. Mills take food, lumber camps take wood and mining camps take ore. X sends workers to the nearest compatible drop-off, then back to work.
- Universities research Elite Army Tactics, Biology, Siege Works and Court Architects. Each upgrade completes once, affects the relevant units or buildings and persists after the University is lost.

These are practice defaults. Your bindings take precedence. See [combat mechanics, sources and approximations](research/field-combat.md).

### Practising repeated actions

Choose an exercise under **Army control**. Start guided to see prompts with your bindings. Each of these exercises runs five times by default.

- **Moving between volleys**. Attack with the archers. When the arrows leave, pull back at least half a tile, then attack again during reload. Repeat until you have three consecutive volleys. Keep everyone alive. Three of the four archers must complete the sequence.
- **Pulling a wounded knight back to a monk**. Select the wounded rider alone, send them back to the monk and hold the other knights in position. The rider has to move about two tiles and regain 10 HP. Bringing the monk up to the line or withdrawing everybody fails the exercise.
- **Switching targets between shots**. Select the handcannoneers and focus each horseman in turn. Switch during reload. An automatic hit on the second rider cannot replace a direct attack order. Both traders must survive.
- **Surrounding archers**. Send two groups of horsemen around different sides. Once they have split, attack from each side. The two hits must land within two seconds of each other.
- **Baiting a cavalry charge**. Hold your spears in place. Once the knight commits, pull the targeted archers behind the spears without getting hit.
- **Defending two camps at once**. Shelter miners in the outpost, switch to the wood line and focus the attacking knight with crossbows. Return the miners to work once the danger has passed.
- **Covering reinforcements**. Intercept the knight with spearmen. Move the new archers to the existing archers and add them to group 1. Keep the incoming archers unharmed.

On the results screen, open **Details** beside an attempt to see when you selected the group, issued the order and finished. For a mangonel dodge, reaction time starts at launch. The report also shows your firing streak or health recovered where relevant. You can repeat a single objective from that attempt and then retest the full scenario.

Under **Brief and camera**, new Live scenarios use **Aim before firing** for ranged infantry and mangonels. Changing targets or moving before release interrupts aim. Existing scenarios without this option retain instant release. In **Units and buildings**, select a compatible enemy guard or raider to enable retreating between shots, moving around spears, pulling back injured troops or aiming at groups. See [attack timing](research/mechanics-transfer.md) and [opponent behavior](research/tactics.md) for the data and remaining differences.

### Practising attack timing

- **Knights.** A charge hits on contact. At close range a sword swing takes half a second. Pull out too early and the swing is cancelled.
- **Ranged infantry.** With **Aim before firing**, the target takes damage when the shot lands. Move after release and the shot continues. Changing focus cannot redirect a shot already in the air. Several archers may waste arrows on the same low-health target.
- **Siege.** Watch the progress ring or select the engine to check whether it is packing or deploying. A mangonel needs a second to pack after firing. A trebuchet needs three seconds to deploy and two to pack.
- **Mixed groups.** Nearby cavalry and siege given one move order travel at the slower pace. Give cavalry a separate order to chase or retreat at full speed.

The [melee](research/melee-timing.md), [siege](research/siege-timing.md), [ranged](research/mechanics-transfer.md) and [formation](research/spacing.md) notes distinguish reference data from estimates.

### Setting up a fight in the editor

Choose **Live** combat. Under **Objectives**, select **Surround ranged troops** and choose enemy ranged infantry, or **Draw a charge into spears** and choose the friendly group that should draw the charge. The second rule also needs a friendly spear line and enemy cavalry.

For **Bring reinforcements to a group**, choose the incoming troops as the placement. Set the control group to the number already assigned to the front line. Choose a **Melee escort** to require a player-directed interception, and enable **Reinforcements must take no damage** to practise a clean crossing. The scoring follows the units as they move. The incoming troops must travel at least 60% of the initial gap, reach within two tiles of the front line and spend one second together after joining the group.

For attacks on two locations, place separate raids, give each one its own target and open both objectives at the same time. A direct attack objective can specify the attacking group and friendly units to keep alive. A worker protection objective can require a return to work. Save separate camera views if you want to practise switching between locations.

### Practising reactions

In **Army control**, select **Stopping a cavalry charge** or **Dodging a mangonel volley**. Both start with five attempts. **Vary setup** can change the side, angle and timing of the attack. Try the same setup if you want to repeat one input. Hints show your own key assignments.

- **Stopping a cavalry charge**. Select the spearmen with 1. Right-click into the path between the knights and traders, then hold position with V or stop with S. The spears need a moment to set. The objective counts when an ordered spearman intercepts a charge and the group survives. Watch for lowered weapons and a ring over a stunned rider.
- **Dodging a mangonel volley**. Select the archers with 1. Wait for the stones to leave the mangonel, then right-click to move sideways. With Hints on, three circles show where the stones will land. With Hints off, follow the stones and their shadows. The targeted group must take no hits, and at least one threatened unit must escape after release.
- **Attack ground**. Select a mangonel in a Live scenario, press G and left-click where the target will be. The engine moves into range if necessary and fires at that point until redirected. A direct-hit objective still needs a targeted attack. To withdraw after one volley, queue a move with Shift before release.
- **Formation**. Line, wedge and spread orient to the march. You can spread a stationary group or open the formation while retreating. Hold position keeps a unit anchored.

These are default keys. In the editor, choose **Live** combat, then **Brace against cavalry** or **Dodge a mangonel volley** as the success condition. On an advancing enemy placement, **Attack first** can prioritize villagers and traders, siege engines or ranged infantry. A mounted raid can ride past a distraction to reach its target. An empty camp or a target that escapes forces it to reassess locally.

See [charge and brace timing](research/charge.md), [mangonel flight and damage](research/volley.md) and [formation movement](research/spacing.md).

## Limits of this version

The simulation models local decisions. Opponents have no strategic planner or resource economy. Workers use short gathering routes and abstract loads. Repair costs, trade income, fishing income, age prerequisites, wall climbing, naval trade routes and civilization bonuses are outside the model. Construction is immediate and aging up uses two generic landmarks.

Movement uses unit centers and a graph of connected terrain regions. Large units can fit through narrow channels. Nearby fighters separate in live combat, but formations and collisions are approximate. Combat runs at 30 Hz. Live mangonel shots resolve on landing. Aimed infantry shots and defensive arrows also travel in Live exercises with aiming enabled. Naval broadsides and other direct siege attacks resolve on release. Charge timings, spear interception, projectile speed, splash, healing, garrison volleys and pursuit use trainer approximations. In practice combat, defenders have a health floor and raiders retreat at about 64% HP. Population limits apply to population-block exercises.

## Build and host the website

On Linux, install Godot 4.8 stable and its matching export templates. The build script also recognizes a local `.tools/godot` and `.tools/web_nothreads_release.zip`.

```sh
tools/export-web.sh
python3 tools/serve-web.py
```

For a pack of editable example files, run `godot --headless -s tools/export-scenarios.gd` after building. This checks that every file can be read back and writes `dist/scenarios.zip`. Unzip it and import individual JSON files in the editor.

For a public site, serve the contents of `dist/web/` on a static HTTPS host or upload `dist/aoe4-trainer-web.zip` to a host that unpacks archives. Serve the site as a top-level page, with `application/wasm` for the WASM file. Enable gzip or Brotli on WASM, JavaScript and PCK files to reduce initial transfer. Revalidate the files on each visit because Godot reuses file names across releases. This build runs on one thread and needs no backend, account system or isolation headers.

Web startup caches the engine and game data separately under their SHA-256 hashes. A new game build can reuse an unchanged engine. Browser storage restrictions, eviction or closing a private session can require a fresh download. When local Brotli is available, the publisher prepares a quality 11 compressed engine and verifies it against the export. The cached compressed copy stays in `.tools/brotli/` and the server still prepares gzip.

For updates to the configured Caddy server, use `tools/publish-web.sh SSH_HOST` after exporting and testing. The server needs an existing `/srv/aoe4-practice/current` symlink pointing to a release, plus rsync, bash, gzip, node and sudo access. The script verifies the archive, reuses unchanged files, compresses changed assets and switches the symlink. Caddy serves the new files without a restart. Previous releases remain available for rollback.

For an optional browser check, leave the local site running on its default port, then use Node.js and Playwright in a separate terminal. The test uses a temporary browser profile. Set `CHROME` to a compatible Chromium executable to skip downloading the test browser.

```sh
npm install --prefix .tools --no-save playwright-core
.tools/node_modules/.bin/playwright-core install chromium
NODE_PATH="$PWD/.tools/node_modules" node tools/check-web.cjs
NODE_PATH="$PWD/.tools/node_modules" node tools/check-editor.cjs
NODE_PATH="$PWD/.tools/node_modules" node tools/check-web.cjs --catalog
NODE_PATH="$PWD/.tools/node_modules" node tools/check-web.cjs --coach
NODE_PATH="$PWD/.tools/node_modules" node tools/check-web.cjs --fleet
NODE_PATH="$PWD/.tools/node_modules" node tools/check-web.cjs --field
NODE_PATH="$PWD/.tools/node_modules" node tools/check-web.cjs --editor
NODE_PATH="$PWD/.tools/node_modules" node tools/check-web.cjs --miners
NODE_PATH="$PWD/.tools/node_modules" node tools/check-web.cjs --roster
NODE_PATH="$PWD/.tools/node_modules" node tools/check-web.cjs --transfer
NODE_PATH="$PWD/.tools/node_modules" node tools/check-web.cjs --towns
NODE_PATH="$PWD/.tools/node_modules" node tools/check-web.cjs --hud
NODE_PATH="$PWD/.tools/node_modules" node tools/check-web.cjs --picker
NODE_PATH="$PWD/.tools/node_modules" node tools/check-web.cjs --menus
NODE_PATH="$PWD/.tools/node_modules" node tools/check-web.cjs --startup
NODE_PATH="$PWD/.tools/node_modules" node tools/check-web.cjs --files
NODE_PATH="$PWD/.tools/node_modules" node tools/check-web.cjs --cues
```

Set `TRAINER_URL` to test an existing HTTPS deployment, including its trailing slash. The `--cues` run checks the system arrow, six browser cursor images and their click positions, and direct exits from all three modes. Canvas screenshots omit the system pointer. The `--menus` run measures header height at all five text sizes at 2560×1440 and checks settings controls. The `--startup` run holds back WebAssembly while it exercises setup. It checks invalid file recovery, hotkey changes and reset, text size, profile persistence and canvas dimensions at two display densities. The `--files` run checks file discovery against temporary browser storage, multiple profiles, denied access, manual import and folder input fallback. The main check requests Keyboard Lock, exercises the original 16 scenarios and measures active rendering and camera panning at 1280×800. It plays Sacred Sites and guided control groups through to results, imports any optional profiles described below and checks that both the deployment and history survive a reload. The `--transfer` run plays camera switching, isolates the first objective, completes five attempts and checks the retest on the other site. The separate `--towns` run checks a complete two-Town-Center session using remote queue selection. The `--hud` run exercises blocked queues, multi-building production, idle indicators, saved queue visibility, keyboard navigation and resizing between 1280×800 and 1920×1080. The `--picker` run checks the preview, list controls and camera motion by tracking the white viewport rectangle on the minimap. Set `WEB_SHOTS` to a directory to capture the screens. The measured frame rate covers browser animation callbacks cross-checked against WebGL clears. It does not measure input latency or prove the OS delivers reserved chords. For that check, use a real browser window and **Controls → Find by key**.

## Development and verification

Use Godot 4.8 stable with the matching export templates. Open `project.godot` in the editor or run `godot --path .` after importing. On this machine the local engine is `.tools/godot`. Run from the project root on Linux.

```sh
tools/test.sh
```

The tests isolate history and settings from the player's data. Two optional text fixtures came from [Titus.rkp](https://github.com/ChrisTitusTech/aoe4-config/blob/dc98380865a70ac5c2e4a5e99bf61ac02a52d413/keyBindingProfiles/Titus.rkp) and [Dorfzenter.rkp](https://github.com/JanickWick/AOEIV-Micro/blob/2e76a99f63281bed67d5fb4559b47a3ef4f71072/reference/hotkeys/Dorfzenter.rkp). To enable the optional checks on another checkout, place copies at `.tools/Titus.rkp` and `.tools/Dorf.rkp`. The app builds contain neither profile.

Godot saves `user://practice.json` in browser storage. The shared field simulation is in `src/practice.gd`. `src/match_run.gd` manages deadlines, raids and outcomes. The built-in scenarios in `scenarios/` are direct editor exports. Create and edit scenarios only through the browser editor. The catalog scripts register stable IDs. See [the authoring workflow](AGENTS.md). The standalone editor test reconstructs every scenario from blank drafts and compares the gameplay fields. The browser catalog test compares exports with shipped files. Godot validates designs before play, import, save or sharing. `src/authored_match.gd` runs them and `src/isolate.gd` reconstructs a single objective. The `--field` browser test plays all 14 Live scenarios using the editor’s Test button. The web test with `--editor` launches all 38 scenarios and exercises creating, testing, saving, repeating, editing, importing, sharing and deleting a scenario. Legacy match scripts remain available for older runs. Number 8 remains reserved for free practice. See **Settings → About** for notices.


## Practice research

- [Player struggles and drill priorities by rank](research/player-practice.md)
- [Recorded gameplay compared with AoE IV mechanics](research/simulator-comparison.md)
- [Interface audit and changes](research/ui-audit.md)

## License and credits

The original trainer code is available under the [MIT License](LICENSE). The [notices](NOTICE.txt) and [art credits](ART.md) identify the engine, fonts and icons and their separate licenses. Unit statistics come from [AoE4 World data](https://github.com/aoe4world/data/tree/4152ba70724e8561c919032e6f0d3c5fbbd26c59). The license covers no third-party trademarks or game assets. This independent project has no affiliation with Microsoft, World's Edge or AoE4 World.
