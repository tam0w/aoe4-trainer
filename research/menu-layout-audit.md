# Desktop menu audit

## What caused the crowding

The menu was always 1,300 Godot units wide. Godot expands the canvas on wide displays, but each menu centered its contents in that fixed width. At the reported 1920 × 950 browser size this used only 1,372 pixels. Reducing the font size could fit more rows but could never put the unused 548 pixels to work.

The menu now keeps a 70-unit margin at each side. The following measurements use the canvas scale at each window size, rounded to the nearest pixel. The sizes refer to the browser content area.

| Browser size | Previous side margin | New side margin | New content width |
| --- | ---: | ---: | ---: |
| 1280 × 800 | 62 px | 62 px | 1156 px |
| 1446 × 774 | 164 px | 60 px | 1326 px |
| 1920 × 950 | 274 px | 74 px | 1772 px |
| 2560 × 1440 | 240 px | 112 px | 2336 px |
| 2560 × 1080 | 500 px | 84 px | 2392 px |

## Where the extra width goes

- **Practice** gives the list more space for drill names and best times. The drill title starts alongside the mode tabs. At 1920 × 950 the preview grows from 359 × 232 to 495 × 320 pixels, retaining the full map image and aspect ratio. The starting units, first objective and hotkey columns share the rest of the space.
- **Controls** widens the action names and the two binding columns. The editor, keyboard targets and headings use the same column positions.
- **Settings** widens both columns and the gap between sections. A subtle row highlight helps connect the label with its control.
- **History and results** give more space to drill names, profile names and the objective timeline. The click targets cover the visible rows.
- **Setup** separates download progress from local file selection. The empty state says no files are selected. A folder search reports the number of profiles and settings files found, including missing types. When several profiles are found, the player chooses one or explicitly keeps their existing hotkeys.

## Text and feedback

The old menu used near-white labels, a 620 font weight and up to double-resolution sampling on dark backgrounds. At fractional display scales the smaller labels looked particularly hard-edged. The revised menu uses a 570 weight for labels, 500 for body text, a softer off-white and 1.5× sampling on lower-density screens. The default stays at 90%. The battlefield keeps its previous contrast and camera scale.

The exit icon sits at the top left, separate from Pause and New setup. It leaves an unfinished run immediately. The cursor distinguishes selecting a friendly unit, moving, focusing an enemy, attack-moving, patrolling, setting a rally point and placing a building. No cursor cue appears over the interface or while the player drags the camera.
