# Scenario authoring

Create and revise playable scenarios **only in the browser Scenario editor**. Use its controls to set placements, objectives, guidance and variation. Automation may operate the same visible controls players use. Do not write scenario definitions by hand, generate them with a script, edit exported values, or add special cases keyed to a scenario ID or title.

If a design needs a missing feature, implement a reusable editor control, validation and runtime support first. Then use the editor to build the scenario. Keep test fixtures separate from the library.

1. Use **Test** in the editor. Check an intended solution, a plausible mistake, the player's hotkeys and alternate attempts.
2. Use **Export file** and copy the downloaded JSON into `scenarios/<id>.json`. Keep existing IDs stable for history. Register new IDs in the library section and catalog check.
3. Run `tools/test.sh`, `tools/export-web.sh` and `node tools/check-web.cjs --catalog` against the local build. Check that every editor export matches its shipped definition. Run the browser editor and relevant gameplay checks too.
