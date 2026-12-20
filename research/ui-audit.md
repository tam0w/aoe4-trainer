# UI audit: browser trainer, 15 December 2026

## What shipped after the audit

The screenshots and measurements below describe the earlier build. The drill list groups 16 scenarios into four collapsible sections. The list scrolls independently of the drill details. The repeated landscape has been replaced by a map of the starting deployment, the initial unit counts and up to eight shortcuts from the active profile. The largest headings are smaller. Important key labels and timers have more room.

The command panel now follows the five-column grid. Select the Objectives header to fold the list. The optional global production queue sits above the commands. Each tile represents a building and shows what it is working on, progress and the number waiting. Click to select remotely or double-click to focus. Idle Town Centers remain visible after training. Population stays in the top bar. Results place every objective on the same time axis.

The Chromium checks covered the menu and play area at 1280×800 and 1920×1080, plus Settings, Controls, results and history at 1280×800. The checks also used the queue to manage two Town Centers through all four objectives. The other layout options and proposed dimensions below are design suggestions.

## Original review

Scope: visual design, copy, navigation and legibility of the current web build. Sources are the screenshots in `.tools/expanded-web/` (practice, library-10, library-13, drill-5, drill-10, drill-13, drill-16, home, towns-mill, towns-results, scenario-review, history, profile-Dorf) and `src/surface.gd`, `src/library.gd`, `src/arena.gd`, `src/practice.gd`, `src/production_match.gd`. No settings screenshot exists, so settings notes come from code only.

All dimensions below are in the design space of `project.godot`: 1440×900, `canvas_items` stretch, `expand` aspect. The screenshots are 1280×800, so everything renders at about 0.89 scale. A 14px label in code shows at about 12.4px in the browser.

## Summary

The in-drill art and the dark teal and gold palette are good and should stay. The main problems are elsewhere.

1. The drill picker spends most of its space on one painted image that is the same for every drill and does not match the in-game art. It shows little about what the drill trains.
2. Small text. Overlines, column headers, key labels and minimap labels are 13 to 14px in code, which is about 12px in the browser.
3. The command card lists commands in a 4-column list. It does not show the hotkey grid layout, which is the thing a hotkey trainer should teach.
4. The same message often appears two or three times at once (placement prompts, group confirmations, keyboard lock state, per-drill meta line).
5. There is no space reserved for a global production queue. The best place is a tray on top of the bottom card. See section 6.

## 1. What works

- **In-drill art.** The flat isometric units, buildings and terrain are original and consistent. Blue against red reads well. Health bars, selection rings and group number badges over units are clear at 1280×800. The sacred site, town center and mill are easy to tell apart.
- **Palette.** `surface.gd` defines one small token set (`BG`, `PANEL`, `RAISED`, `STROKE`, `INK`, `MUTED`, `GOLD`, `MINT`, `WARN`), and every screen uses it. Gold for selection and primary action, mint for success, warm red for misses is a sensible system.
- **Objectives panel.** Title, countdown and a thin progress bar per objective, with the focused one marked by a gold left rule. "Space · Jump" in the header is a good, compact affordance.
- **Minimap.** Named locations (Home, North, East) and the camera rectangle make the multi-front drills understandable.
- **Results table.** Objective, time window, result and progress in four columns is a clear structure.
- **Library structure.** Collapsible categories with counts on the left and a detail pane on the right is the right model for picking a specific situation.

## 2. Defects by priority

### P1. High impact

**P1.1 Hero image takes 40% of the drill card and carries no information.**
`library.gd:145-149` draws `assets/valley.png` into a 828×332 box for every drill. Practice, library-10 and library-13 all show the identical sacred site painting for "Switching between Sacred Sites", "Protecting siege units" and "Getting population blocked". The painted gouache style also clashes with the flat in-game art, so the first screen sets the wrong expectation. The bottom fade is drawn as 96 one-pixel strips (`library.gd:149`), which shows visible horizontal banding at y≈440-490 in the screenshots.

Fix: remove the painting from the drill card. Replace the 332px band with a short drill brief built from real data.
- Card 830×633 stays. Header block at top: overline (category), title 32px serif, one-sentence description 17px.
- Below it, "What you will do": the drill's objectives as a numbered list (title plus time window), 16px. The data already exists in the match setup.
- "Keys used": 4 to 8 key chips with the player's current binding, for example `Ctrl+B  Siege`, using the same chip style as the command card. Unbound keys in `WARN`.
- Footer: best time, last run, attempts. Primary button "Start".
- If an image is wanted, use a small in-engine thumbnail of the drill's own map (rendered by `battlefield.gd`, about 260×160, right side of the header block). It matches the game and differs per drill. Keep `valley.png` for the About page or drop it.

**P1.2 Text is too small on the web.**
Code sizes and rendered sizes at 1280×800:

| Element | Code | Rendered |
| --- | --- | --- |
| Overlines (SCENARIO / ..., RESULTS / ..., SAVED IN THIS BROWSER) | 14 | 12.4 |
| Table column headers (DRILL, MODE, OBJECTIVE) | 14 | 12.4 |
| Top bar "0 / 4 OBJECTIVES" | 14 | 12.4 |
| "ACTIVE OBJECTIVES", "Space · Jump" | 14 | 12.4 |
| Key labels in command card | 14 | 12.4 |
| Camera slot key labels, minimap labels, subgroup chips | 13 | 11.6 |
| Library row subtitles | 15 | 13.3 |

Fix: set a floor of 15px for any label and 16px for anything the player reads during a drill. Use this scale and nothing else:

| Role | Size | Face |
| --- | --- | --- |
| Page title | 32 | Source Serif |
| Card title / drill name in top bar | 24 | Source Serif |
| Section label (overline) | 15, semibold, letter-spaced, sentence case or caps | Manrope |
| Body and table cells | 16 | Manrope |
| Objective rows in drill | 17 semibold | Manrope |
| Key chip text | 16 semibold | Manrope |
| Secondary meta | 15 | Manrope |

This also makes the UI more compact, because the current page titles are 43px (`library.gd:117`) and the drill title in the card is 44px (`library.gd:152`). Going to 32 frees about 20px of height per screen for content.

**P1.3 The command card hides the hotkey layout.**
`arena.gd:582-585` lays commands into a 4-column list in command order. For the Grid profile the important fact is position: A is middle row left, Z is bottom row left. The card shows "Attack move A, Stop S, Patrol D, Line formation Z, Wedge formation X, Spread formation C, Hold position V" as a list, so the player cannot build a spatial map.

Fix: draw the card as the real 5×3 key grid (Q W E R T / A S D F G / Z X C V B).
- Available width is about 776px (`w-left-15` with `left=385`). Tiles 148×40 with 6px gaps give 5 columns in 764px and 3 rows in 132px, which fits the current 157px card.
- Each tile: key letter top-left 14→16px gold, command name 15px ink, truncated with ellipsis.
- Empty slots drawn as a faint outline so the grid shape is always visible.
- When the active profile is not Grid, fall back to the current list.
This is the single change most aligned with "practise individual micro situations".

**P1.4 Repeated messages.**
- Placement mode in drill-13 shows the same instruction three times: the cursor toast "Click to place · right-click to cancel" (`practice.gd:583`), the bottom card "Left-click a target / Right-click to cancel" (`arena.gd:562`), and a Cancel button. Keep the bottom card line and the Cancel button. Drop the toast.
- Group assignment shows "Group 1 · 2 units" as a toast and "G1 2 units" as a chip on the right at the same time (drill-10, drill-16). Keep the chip. Flash its border instead of showing a toast for successful assignments. Keep toasts only for mistakes.
- Keyboard lock state appears as a header button "Keys locked · Exit" and as page subtext "Keyboard locked. Hold Esc to exit fullscreen." (`library.gd:130-132`). Keep the button. Put the Esc tip in its tooltip.
- The meta line "New map and forces each run / Objectives overlap / 100% speed" (`library.gd:154`) is identical on every scenario. Remove it. Show speed only when it is not 100%.
- The overline repeats the row subtitle ("SCENARIO / CAPTURE AND DEFEND" above a row that already says "Capture and defend"). Use the category name as the overline instead.

**P1.5 Objectives panel covers the play area.**
The panel is 370×~200 at top-left (`arena.gd:474`), plus a toast below it. In drill-13 an enemy unit at the left edge is half hidden behind it, and in drill-16 enemies sit right below it.
Fix:
- Cap panel width at 340 and let the hint line wrap to 2 lines max.
- Make the panel translucent (`GLASS` at about 80% alpha) and fade to 40% when the cursor or a unit with a health bar is under it.
- Move toasts to the bottom-center, just above the bottom card, so the top-left stays one block.

### P2. Medium impact

**P2.1 Top bar progress segments read as filled at 0/N.**
In drill-13 the bar says "0 / 4 OBJECTIVES" while three of four segments are gold. Gold means "active", mint means "done", grey means "upcoming" (`arena.gd:407-413`), but at a glance it reads as 3/4 done.
Fix: active segments as a 1.5px gold outline with no fill, done segments filled mint, upcoming filled `STROKE`. Drop the word "OBJECTIVES" and show "0/4" at 16px next to the bar.

**P2.2 Hint text with repeated keys looks like a typo.**
The hint "Each house adds 10 spaces. Use [Period], [Q], [Q]." comes from `production_match.gd:91`, where the template has three commands and two resolve to Q in the Grid profile. Fix: render hint commands as "label key" pairs, for example "Idle villager [.]  Build [Q]  House [Q]". `resolved_hint()` in `arena.gd:376` already has both `binds.label` and `binds.display`.

**P2.3 Raw command names in feedback.**
"Queued · Tech Upgrade Archer × 1" (drill-5) comes from `cmd.capitalize()` in `practice.gd:646`. Use `binds.label(cmd)` so it reads "Queued Upgrade archers". Same audit for any other `_note` that formats a raw command id.

**P2.4 Bottom card left block is unclear.**
"Siege × 2 / Age II / Line / Set group 1". The last line is the last command echoed (`arena.gd:557`), which reads like an instruction. "Age II" is constant in most drills. Fix: line 1 unit name and count, line 2 only state that changed (formation, queued count, following). Remove the last-command echo, the group chip already confirms it. In drill-5 the line "Upgrade archers" under "Archery Range" is the same echo.

**P2.5 Results screen wastes the card and hides the useful comparison.**
The progress column is a full bar on every met row, which repeats "Met at". About 110px of the card is empty. There is no comparison to the previous best.
Fix:
- Replace "Time available", "Result" and "Progress" with one timeline column: a bar from open to due, a marker at the time it was met, mint or warn. This shows the overlap between objectives, which is what these scenarios train.
- Header line: "5 of 5 met · 0:46.0 · best 0:44.2 (+1.8s)".
- Rewrite the stats footer in plain words: "Town Center idle 0.3s · Longest gap 0.1s at home · 39 inputs". Drop "0 unassigned keys" when zero.
- Make "Retry same map" the primary gold button. Rename "New scenario" to "New map". Keep "Back to drills" as a text link at left.

**P2.6 Drill names.**
Most titles describe the skill ("Managing two Town Centers", "Splitting an army"). "Getting population blocked" describes the failure. Rename to "Housing under pressure" or "Unblocking population". Keep all names in the same form: verb-ing plus object, under 28 characters.

**P2.7 Scenario and Guided toggle has no explanation.**
The toggle at the top of the library does not say what changes. The selected state is a gold border only. Fix: fill the selected segment with `RAISED` and gold text, and add a 15px muted line under the card title, for example "Guided: one step at a time, fixed map" and "Scenario: overlapping objectives, new map each run". Show it once there and remove it everywhere else.

### P3. Polish

- **Brand.** "tam0w’s AoE4 practice" in 27px serif (`library.gd:97`) takes 340px of header. Use a short neutral product name at 20px, and avoid the game's name in the brand mark.
- **Header buttons.** "Fullscreen + keys" and "Practice keys >" sit next to each other with the same style. The second one goes to Controls, which duplicates the Controls tab. Turn it into a profile switcher (dropdown of profiles) or remove it and show the profile name on the Controls page only.
- **Nav labels.** "Practice, History, Controls, Settings" is fine. Consider "Drills" and "Hotkeys" if the user prefers plainer words.
- **History.** Seven columns where Profile and Pace are almost always the same value. Group rows by drill with best time and last 5 runs as a small sparkline. Keep the flat table behind a "All runs" toggle.
- **Profile details modal.** "144 of 174 practice actions have keys. Read 144 of 272 active records, including shared Grid slots where applicable. Other records are outside the trainer. Unbound keys stay empty." Rewrite to "144 of 174 trainer actions have a key. 30 are unbound." with a "Show unbound" link. Shrink the modal to fit its content, it has about 100px of empty space.
- **Controls page.** In the dimmed background of profile-Dorf the live input bar text and the import helper text appear to overlap ("Press a key or mouse bu..." runs into "Import a local .rkp file..."). Verify without the modal and fix the layout.
- **White ring vs gold ring** on the map (drill-13, drill-16). Gold is the current objective. The white ring has no legend. Use a dashed gold ring for "other active objective" and label it with the objective number.
- **Pause overlay** says "Only completed runs are saved." That is useful. Keep it.

## 3. Navigation

Current flow: Practice (library) → Start → drill → results → Back to drills / New scenario / Same setup. History and Controls are top-level tabs.

Recommended:
- Library row click selects, double-click or Enter starts. Add up/down keys and Enter for keyboard-only use since the player has hands on the keyboard already.
- Results should keep the left drill list visible, or at least offer "Next drill" so the player can work through a category without returning to the library.
- Pause menu should list: Resume, Restart, Keys for this drill, Quit to drills. Check the current pause panel (`arena.gd:656-669`) against that.
- "Free practice" belongs in the drill list as its own row at the bottom, not as a third button next to the mode toggle.

## 4. Copy rules for the implementer

- One message in one place. If the HUD shows it, do not toast it.
- Toasts only for mistakes or state the player cannot see elsewhere.
- Use the player's binding with the action name, never a bare key or a raw command id.
- No meta lines that are the same on every drill.
- Sentence case everywhere except short overlines.
- Times as `0:46.0` in headers and `46.0s` inside tables, not both styles on one screen.

## 5. Layout reference for the drill HUD (1440×900)

| Region | Current | Proposed |
| --- | --- | --- |
| Top bar | 0..78, full width | 0..64. Title 24px, progress 0/N centered, timer, three buttons 96×40 |
| Objectives panel | x22 y97, 370 wide, variable | x16 y76, 340 wide, max 4 rows plus a 2-line hint |
| Group chips | right edge, y96, 143×44 each | unchanged |
| Population chip | floating at w-425, y96 | moves into the production tray |
| Toasts | under objectives panel | bottom-center, 12px above the production tray |
| Production tray | none | x0..w-264, y=bottom card top − 56, height 52 |
| Bottom card | 157 tall, left 385 selection, 4-col command list | 150 tall, left 340 selection, 5×3 key grid |
| Minimap | 230×230 bottom-right | unchanged |

## 6. Room for the global production queue

The queue needs to be visible at all times, readable at a glance, and clickable to jump to a building. Options:

1. **Tray on top of the bottom card (recommended).** A 52px strip from x=0 to the minimap's left edge, sitting directly on the bottom card. It reads as part of the HUD, never covers the objectives, and stays near the command grid where the player's eyes go after queuing.
   - Left end: population "45 / 50" at 17px semibold, `WARN` with a house icon when blocked. This replaces the floating "Queue blocked 5/5" chip.
   - Then one tile per production building, 44×44, 6px gap. Tile shows the unit icon being made (24px), a count badge bottom-right (14→15px), a 3px progress bar along the bottom edge, and the building icon at 12px top-left.
   - Idle building: tile border `WARN`, unit icon replaced by a dim building icon, label "idle". This is the state the player must notice.
   - Fits about 20 tiles in 1176px. Group by building type when there are more.
   - Click selects the building, double-click centers the camera, matching the "Space · Jump" pattern.
2. **Vertical column on the right under the group chips.** Uses empty space on the right edge, but fights with the group chips and enemies arriving from the east, as in drill-16.
3. **Inside the top bar center.** The top bar has free space between the title and the timer. It is the least intrusive, but 64px is too short for icons plus progress, and it competes with the objective progress bar.

Option 1 also needs the bottom card to lose about 7px of height and the selection block to shrink from 385 to 340 wide, which the P2.4 copy cut already allows.

## 7. Handoff order

1. P1.2 type scale and P1.4 duplicate removal. Small diffs, large legibility gain, and they set the sizes the rest builds on.
2. P1.3 grid command card and section 6 production tray. These share the bottom HUD layout, so do them together.
3. P1.1 drill card rebuild without the painting.
4. P1.5 objectives panel, P2.1 progress segments, P2.2 and P2.3 copy fixes.
5. P2.5 results timeline, then the P3 list.

Check every change at 1280×800 and 1920×1080 in the browser build, since `expand` aspect changes the free space on the right and bottom.
