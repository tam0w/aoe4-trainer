# Controls and settings

Open [aoe4-trainer](https://aoe4.tamimmuhammed.com/) in a desktop browser with WebGL 2. You can use the default controls, import your hotkeys and settings separately, or change individual shortcuts.

## Setup

On your first visit you can choose files while the trainer downloads. To reopen setup, go to **Settings → Find game files**. Leave **Choose later** selected if you want to browse the scenarios first.

**Choose AoE IV folder** gives the browser access to a folder you select. Start with `Documents/My Games/Age of Empires IV`. The trainer also checks common Documents, OneDrive and Steam Proton paths under the selected folder. **No files selected** means there is nothing ready to import.

| File in the AoE IV folder | What to import |
| --- | --- |
| `keyBindingProfiles/*.rkp` | Select the hotkey profile you play with. |
| `configuration_system.lua` | Review the supported settings before applying them. |
| `Users/<ID>/configuration_user.lua` | Choose this file manually if you want to use it instead of the system settings. |

You can also drag individual files onto setup or use **Choose .rkp or .lua files**. Files are read locally and the originals stay untouched. The trainer saves one active profile, your settings, scenarios and history in this browser. Clearing site data or closing a private session can remove them. [Export your own scenarios](editor.md#sharing) before switching browsers.

## Hotkeys

1. Use the default hotkeys or open **Controls → Import hotkeys**.
2. Select **Find by key** and press a shortcut to see its actions. **Unassigned** lists actions with no hotkey. **Conflicts** shows shared shortcuts. In **Settings → Match keys by**, choose **Position** for the physical key or **Character** for the character it produces.
3. Click any key slot to rebind it locally. Set **Double tap** before recording a repeated press. To change a modifier combination, hold all modifiers, then press the final key. The app keeps one active profile copy. Importing another file or restoring the default keys replaces that copy. The original file stays untouched.
4. Check **Settings** separately for exclusive control groups, the double-tap interval, selection behavior, camera speed, zoom and drag direction. Those preferences are independent of the profile.
5. Choose a drill and open **Edit drill keys** for the shortcuts used in its hints. An unbound action can often be done via the command buttons or mouse selection. A task requiring a specific group command may need a local assignment.

The importer reads the active Grid or Fully Remappable section. It supports a subset of common commands and shared Grid slots. In a conflict, a matching command in the active selection or menu has priority, followed by the first matching global command. Explicit Shift shortcuts take priority over batching. Check conflicts before relying on the trainer for a particular setup.

## Troubleshooting

**If a shortcut switches tabs**, use the fullscreen button at the top right of the trainer in a Chromium browser. Allow keyboard access if prompted. The browser's own fullscreen shortcut skips this request. Hold Escape in Chrome to leave locked fullscreen, or open **Pause** and use its fullscreen control.

Use **Controls → Find by key** to check which shortcuts reach the trainer. Without keyboard access, `Ctrl+1` can switch tabs and `Ctrl+W` can close one. Operating system shortcuts can still take priority in fullscreen.

**If a binding is missing**, check **Unassigned** and **Conflicts**. If you imported a profile before support for an action was added, import it again. This replaces any local edits to the active profile.

## Settings

Choose **Settings → Import AoE IV settings**. Open `configuration_system.lua` from `Documents/My Games/Age of Empires IV`. Review the changed values and choose **Apply** or **Cancel**. The reader accepts named settings in literal tables and never executes Lua. Only supported values are saved in this browser. Your original file and hotkeys stay unchanged.

The current mappings cover drag speed and direction, the wheel zoom step and selection box opacity. The zoom step approximates the game's wheel multiplier using the trainer's 12% baseline. Edge width and keyboard and edge speeds remain manual. See the [settings audit](../research/settings-audit.md) for details about the other settings and camera behavior.

**When cycling units** determines whether unit shortcuts select, center or follow. **When selecting production buildings** independently controls whether selecting a building moves the camera. **Minimap size** offers 100%, 125% and 150%. Alt+M cycles sizes with default hotkeys. **Health bars** can be contextual, always visible or hidden. The wounded-knight cue stays visible. Military-wide selection leaves regular scouts on their route. Alt+/ selects the next idle scout.

**Settings → Interface → Text size** adjusts text, icons and menu spacing from 80% to 100% (default 90%). Battlefield zoom is independent.

**Settings → Camera** controls pan speed and edge scrolling. The default edge width is 128 canvas units, adjustable from 4 to 128. Keyboard and edge panning both start at 850 units per second. Drag speed is a percentage of pointer travel.

## Controls

The examples below use the default hotkeys. Check **Edit drill keys** on a scenario if you imported your own.

On the minimap, left-click to move the camera or right-click to order selected units. Drag a box for group selection. Double-click a unit to select matching units in view. Ctrl-click a unit type in the bottom bar to keep that type, Shift-click to remove it. Right-click to cancel a pending order. Escape cancels, deselects, then pauses. Pause also has an on-screen button.

With the built-in keys, select your spearmen with Ctrl+X and assign them to group 1 with Ctrl+1. Select archers with Ctrl+V, then use Shift+1 to add them. Select the spearmen again and press Ctrl+Alt+1 to remove them. Press 1 to select the remaining archers, or tap it twice to center the camera. Ctrl+Shift+3 moves the selection to group 3 and removes its other group memberships.

Selection and movement use your normal pointer. A move order briefly pulses at its destination. The pointer changes to crossed swords for a targeted attack, a crosshair for attack-move, a route for patrol, a hammer for construction, a flag for a rally point and a house with an arrow for shelter.

With nothing selected, the bottom bar offers selection shortcuts for the units on this map. Saved camera views and relevant camera commands appear when available. Camera hotkeys still work even with a unit selected.

The command panel keeps the positions of the original grid slots. Each command displays your current binding. Click the Objectives header to collapse the list to the current goal and its deadline. Click again to expand it.

Hold the pointer just inside the battlefield edge for 75 ms to pan. The top band begins below the top bar. To pan diagonally up and left, hold the pointer near the left edge just below Objectives or in the exposed corner above it. The upper-right edge follows the control groups. The lower band sits above the command panel and follows the production queue and minimap. Hold the pointer just above and to the left of the minimap to pan diagonally down and right. The controls themselves do not trigger a pan. You can also hold the arrow keys or drag with the middle mouse button. Imported profiles can change or remove these bindings. You can check them in **Controls → Camera**.

Press Space to jump to the latest attack. Press it again within 2.5 seconds while centered to cycle through up to six recent contacts. With no recent attack, Space centers the current objective. Click an objective to see its location. On the minimap, the gold ring marks the current area and smaller white rings mark other active locations.

Select villagers and press G to seek the nearest shelter, or press F and click a friendly Town Center, outpost or keep. A right-click on a Town Center sends workers carrying resources to drop them off. Empty-handed villagers can enter directly if **Right-click to garrison** is enabled. Select a Town Center and press R to ring the Town Bell. Shift+G sends sheltered workers back to their previous jobs.

Active buildings appear above the command panel even when you move the camera or select an army. Each tile shows the current unit or research, its progress and the number waiting behind it. Hover for details. Click to select the building remotely, then use its normal shortcuts. Double-click to move the camera to that building. Ctrl-click to remove the last item queued at that producer while keeping the camera and selection in place. When a Town Center finishes its queue, the tile stays visible and reads **Idle**. **Blocked** means a completed unit needs population space. The page button appears when the queues no longer fit on one row. To hide the tiles, turn off **Global production queue** in Settings.

Hold Shift to queue a batch. Each unit goes to the shortest queue. Right-click to set a rally point for future arrivals. Cycle individual Town Centers to give them different rally points.

- **Attack ground**. Select a mangonel in a Live scenario, press G and left-click where the target will be. The engine moves into range if necessary and fires at that point until redirected. A direct-hit objective still needs a targeted attack. To withdraw after one volley, queue a move with Shift before release.
- **Formation**. Line, wedge and spread orient to the march. You can spread a stationary group or open the formation while retreating. Hold position keeps a unit anchored.
