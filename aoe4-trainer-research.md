# A Linux practice trainer for AoE IV

Decision brief · 13 December 2026

**Build an offline desktop trainer with one small, playable map.** Start with the habit of leaving a fight, fixing something at home and getting the right units back under control. A copied hotkey profile should be the only game file needed. Use existing in-game scenarios later to check whether the practice carries over.

The strongest reason to build is the combination of an unusual personal layout, real consequences for a wrong selection, and a game-free practice loop. Each piece already exists somewhere. If the goal narrows to memorizing building shortcuts or rehearsing combat in the actual game, existing tools become compelling.

## What people can use today

| Tool | What it offers | Fit for this project |
| --- | --- | --- |
| [Aegis](https://github.com/alexwidua/aegis) | Timed building shortcuts. Its [changelog](https://github.com/alexwidua/aegis/blob/master/CHANGELOG.md) includes custom binds and keyboard layouts. | A good warm-up for build menus. No continuing fight to return to. |
| [AoE4 Analyzer](https://aoe4analyzer.app/hotkeys/practice) | Default and pro layouts, timed sequences, mistake review and slowest tasks. | Explicitly skips some browser-reserved combinations, including Ctrl+1 and Ctrl+W. |
| [Academix](https://aoe4academix.com/ru/hotkeys) | The indexed page advertises local .rkp import, a hotkey reference and training rounds. | Worth trying for recall alone. The live links redirected to an access screen. I could not verify import coverage. |
| [AOEIV-Micro](https://github.com/JanickWick/AOEIV-Micro) | Browser simulation with kiting, focus fire, group management, subgroup drills, minimap, camera and simulation tests. | Closest independent project. Its [import script](https://github.com/JanickWick/AOEIV-Micro/blob/2e76a99f63281bed67d5fb4559b47a3ef4f71072/scripts/import-hotkeys.mjs) generates a preset during development and covers only a subset of the relevant binds. |
| [Age Up Coach](https://macromindgg.com/features/hotkey-coach/) | Advertises eight drills using the player's own keys, including army splitting, queued orders and production. | Windows companion for a running borderless AoE IV skirmish. |
| [Micro Challenge v4](https://www.reddit.com/r/aoe4/comments/1s6sphz/micro_challenge_v4_is_now_available/) | Scripted opponents and rapid retries. The author lists The Sultans Ascend as required and reserves groups 8 and 9 by default. | Strongest benchmark for real micro. Avoid hijacking a player's group keys for trainer controls. |
| [Map Awareness Training](https://www.reddit.com/r/aoe4/comments/1q5wvgo/map_awareness_training_mod/) | Random raids on vulnerable villagers in different corners during a game against AI. | Closest in-game example of divided attention. |
| [Ultimate Unit Tester](https://www.reddit.com/r/aoe4/comments/1lm39jm/ultimate_unit_tester_mod_release/) and [Build Order Trainer](https://github.com/RasokMaxus/AoE4-BuildOrderTrainer) | A sandbox for unit matchups and a separate mod that evaluates progress against real game state. | Useful for checking individual interactions and studying how to score actual outcomes. |

I reviewed documentation, project source and author reports. I did not play-test these products. I found no explicit project license in the AOEIV-Micro repository I examined. I would use it as a design reference and implement our own small simulation with original graphics.

## Which route fits?

**A crafted map with SCAR scripting** has the best fidelity. AoE IV handles the active profile, pathfinding, combat timings and all the small behaviors a simulator can get wrong. [Microsoft's scripting guide](https://support.ageofempires.com/hc/en-us/articles/55101263434004-Introduction-to-Scripting) covers scenario logic. An [older community API reference](https://aoemods.github.io/aoetypes-docs/modules.html#Camera_GetCurrentPos) describes querying the camera and [selected squads](https://aoemods.github.io/aoetypes-docs/modules.html#Misc_GetSelectedSquads). The [group-selection callback](https://aoemods.github.io/aoetypes-docs/modules.html#UI_SetControlGroupSelectedCallback) can fire for a UI click or a hotkey. I could not confirm a current general API for every attempted chord, including mistakes that issue no command.

Linux alone does not rule this out. [A mod author describes using Steam and Proton](https://forums.ageofempires.com/t/aoe4-content-editor-game-mode-mods-incorrectly-categorized-as-observer-after-update-17-0/291176). The [editor is separate](https://support.ageofempires.com/hc/en-us/articles/5407791017108-Launching-the-Age-of-Empires-IV-Content-Editor), and some logic can be tested with a mock engine, as [Build Order Trainer](https://github.com/RasokMaxus/AoE4-BuildOrderTrainer) demonstrates. The [official integration test](https://support.ageofempires.com/hc/en-us/articles/4898763114388-Testing-a-Mod) loads the built mod in AoE IV. I found no supported game-free equivalent. That is the deciding constraint.

**A standalone browser simulation** could run an entire scenario and would be easy to share. AOEIV-Micro demonstrates how far this can go. The risk is input capture. [Keyboard Lock](https://developer.mozilla.org/en-US/docs/Web/API/Keyboard/lock) has limited browser support and the OS can withhold shortcuts. [Chrome also requires programmatic fullscreen](https://developer.chrome.com/docs/capabilities/web-apis/keyboard-lock). If sharing by URL becomes the priority, first test every essential chord in the target browser.

**A native desktop trainer** gives us direct control of the simulation, replay, and input events delivered to the focused window. My default is Godot 4 with 2D units, a tilted map view, readable silhouettes and a minimap. It exposes [physical and logical keys, location and repeat events](https://docs.godotengine.org/en/stable/classes/class_inputeventkey.html), [extra mouse buttons](https://docs.godotengine.org/en/stable/classes/class_@globalscope.html#enum-globalscope-mousebutton), and [headless execution](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html). Test the [Wayland and X11 paths](https://docs.godotengine.org/en/stable/tutorials/platform/linux/wayland_x11.html) early. Linux desktop shortcuts can still win. Give the player a live input check before scoring a drill.

## What I verified in real profiles

I read two public files as text and compared the nonempty key combinations for each shared group and command name. Both files contained Grid and Fully Remappable sections, with the latter disabled.

- In [Titus.rkp](https://github.com/ChrisTitusTech/aoe4-config/blob/dc98380865a70ac5c2e4a5e99bf61ac02a52d413/keyBindingProfiles/Titus.rkp#L4985-L4989), 55 of 251 shared entries differed. Setting group 1 uses Alt+1 in Grid and Ctrl+1 in the other section. The [active archer command](https://github.com/ChrisTitusTech/aoe4-config/blob/dc98380865a70ac5c2e4a5e99bf61ac02a52d413/keyBindingProfiles/Titus.rkp#L3044-L3060) accepts Ctrl+V or 2. The [other copy](https://github.com/ChrisTitusTech/aoe4-config/blob/dc98380865a70ac5c2e4a5e99bf61ac02a52d413/keyBindingProfiles/Titus.rkp#L16712-L16728) is empty. Focus selection and cycle Town Centers have mouse side-button alternatives.
- In [Dorfzenter.rkp](https://github.com/JanickWick/AOEIV-Micro/blob/2e76a99f63281bed67d5fb4559b47a3ef4f71072/reference/hotkeys/Dorfzenter.rkp), 13 of 251 shared entries differed. Jump to last event uses Slash in Grid and Space in the other section.

These are two examples of a failure mode. They give no estimate of how common it is. The [AOEIV-Micro importer](https://github.com/JanickWick/AOEIV-Micro/blob/2e76a99f63281bed67d5fb4559b47a3ef4f71072/scripts/import-hotkeys.mjs) stores groups by name across the whole file, so a later group can overwrite an active one. Its mapping also leaves out saved camera positions, capital focus, class-specific selection and mouse side buttons. Doing this well is a good reason to start with our own importer.

### How to avoid teaching the wrong keys

1. Read a copy from [Documents/My Games/Age of Empires IV/keyBindingProfiles](https://forums.ageofempires.com/t/is-there-a-file-for-the-keyboard-keys-that-can-be-backed-up-and-restored/276574) or any folder. Parse the text as data. Never execute it or write back to the original. No game installation, account or upload required.
2. Choose the active layout first. Preserve alternate binds, empty slots, events and repeat metadata. Grid commands can name a row and column. The selected building, unit or open menu gives the slot its meaning. [Official remapping guidance](https://support.ageofempires.com/hc/en-us/articles/7473968190356-Fully-Remappable-Keys) explains why many apparent conflicts are harmless.
3. Show each drill's required actions and what resolves to them. Distinguish unbound, unsupported, conflicting and undetected inputs. Let the player test a chord and see its effect. Never silently fill a blank with a default. A missing optional action should leave other drills playable.
4. Separate selecting a group from focusing it, selecting a Town Center from moving home, and jumping to an event from recalling a saved location. Match camera behavior and group exclusivity independently when the file cannot tell us. [Xbox's command guide](https://news.xbox.com/en-us/2021/10/22/age-of-empires-iv-hotkeys-revealed/) and the [Season One changes](https://www.ageofempires.com/news/age-of-empires-iv-season-one-update-release-notes/) document the distinctions, eight saved locations and mouse buttons 3–5.
5. Make the visible area matter. [Patch 13.1](https://www.ageofempires.com/news/age-of-empires-iv-patch-13-1-4420/) added on-screen classes including ranged infantry. [Update 17.0](https://www.ageofempires.com/news/age-of-empires-iv-update-17-0/) added more global and on-screen categories. Ranged infantry, all ranged units, and a hand-picked archer group can be three different sets. Track which units actually received each order.

## A first session worth playing

**The first playable drill is a 90-second interruption.** Save the front and home views. Group archers and knights separately. Leave a few more archers defending home. At the front, keep the archers moving and pull the knights clear of approaching spearmen. The Town Center needs another villager. A moment later a raid threatens the gold miners. Get the miners to safety and return to the fight before the spears reach the archers.

The first interruption rewards queueing remotely if the player's settings allow it. The second gives a reason to actually look home. A saved camera returns to a place. Focusing a group finds troops that may have moved while the player was away. Both routes should work. A global ranged order that pulls home defenders out of position should have a visible cost.

**Progression for a Gold player**

- Start quiet. Repeat the camera and group switch with no enemy pressure. In a technique drill, require the chosen method and show the player's own bind after a miss.
- Add one moving threat. Mix in box selection, group assignment, adding reinforcements, focus fire, attack-move and retreat. Practice each error in isolation.
- Combine the tasks. Vary the alert time and which side is attacked. In open practice accept any successful method, record how it was done and remove key prompts. Repeat the failed few seconds immediately, then try a fresh variation.

**Feedback should explain the mistake.** An example debrief might read “You reached home in 0.8 s. The Town Center stayed idle for 4.1 s. Your first order back moved three home defenders. Retry from the raid.” Those numbers are illustrative. Keep separate times for seeing the right area, issuing a useful order and resuming control. Track clean runs, accidental recipients, missed alerts, losses and idle seconds. Report speed alongside accuracy. Repeated inputs earn nothing on their own.

The [SC2 Tactical Trainer](https://osvaldoga.github.io/sc2-trainer/) shows a useful divided-attention format. [Huang and colleagues](https://jeffhuang.com/papers/MasterMaker_TOPICS17.pdf) observed associations between grouping habits and skill in StarCraft II. That is a rationale for practicing under pressure, with no guarantee of a rank increase in AoE IV.

## How to test without installing the game

**First prove input accuracy.** Use small synthetic profiles modeled on the cases above, including a file with Fully Remappable active, then check the player's actual file when available. Test conflicting contexts, secondary binds, numpad, side buttons, press versus hold, double-taps, focus loss and unfamiliar commands. A real keyboard and mouse check on the target desktop covers inputs the OS may intercept.

**Then prove the practice loop.** Keep world updates independent of graphics. Replay timed keyboard and mouse events against a fixed scenario seed, checking the camera rectangle, selected IDs, order recipients, queue and score. Run those tests headlessly. Run a windowed Linux test from profile import through restart and saved results. Include failure cases where the player presses every expected key in the wrong context. The score must catch them.

**Finally check transfer.** Keep a few unseen scenario variations for later tests. Compare clean completion and time to the first correct order across sessions. When playing AoE IV again, compare a similar situation in a skirmish or existing mod. That check can happen on a separate gaming machine. It is outside the routine development loop.

[AOE4 World's data](https://github.com/aoe4world/data) gives a starting point for movement, range and attack timing. Use a named snapshot. Exact formation turns, pathfinding, animation cancellation, projectile timing and multiplayer delay remain uncertain. Until measured in-game, avoid frame-perfect scores or claims that a simulated fight predicts a ladder result.

**Scope boundary.** Ship the smallest loop that makes a wrong selection matter. Defer a full economy, every civilization, a scenario editor, accounts, leaderboards and a second mod project. Reconsider a mod if the main thing left to improve is engine-specific combat timing.
