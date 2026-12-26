# Development

The trainer is a Godot project exported as a static website. Run the commands below from the repository root on Linux.

## Setup

Install Godot 4.8 stable, the matching web export templates and Python 3. The scripts use `godot` on your path or `.tools/godot`. You can also set `GODOT` to the executable's absolute path. The export script accepts a local copy of the template at `.tools/web_nothreads_release.zip`.

```sh
tools/export-web.sh
python3 tools/serve-web.py
```

Open [the local trainer](http://127.0.0.1:8060/). Rebuild after changes. Opening the HTML file from disk skips the HTTP server and the game won't load.

For a pack of examples, run `godot --headless -s tools/export-scenarios.gd` after building. This checks that each scenario can be read back and writes `dist/scenarios.zip`. Unzip it to import individual scenarios in the editor.

## Testing

Run `tools/test.sh` for the headless Godot suites. They use a temporary data directory.

Two optional text fixtures came from [Titus.rkp](https://github.com/ChrisTitusTech/aoe4-config/blob/dc98380865a70ac5c2e4a5e99bf61ac02a52d413/keyBindingProfiles/Titus.rkp) and [Dorfzenter.rkp](https://github.com/JanickWick/AOEIV-Micro/blob/2e76a99f63281bed67d5fb4559b47a3ef4f71072/reference/hotkeys/Dorfzenter.rkp). To enable the optional checks on another checkout, place copies at `.tools/Titus.rkp` and `.tools/Dorf.rkp`. The app builds contain neither profile.

For browser tests, leave the local server running. In a second terminal, with Node.js and npm installed, run the following commands. If you already have Chromium, set `CHROME` to its path and skip the install command for Chromium.

```sh
npm install --prefix .tools --no-save playwright-core
.tools/node_modules/.bin/playwright-core install chromium
export NODE_PATH="$PWD/.tools/node_modules"
node tools/check-web.cjs
node tools/check-editor.cjs
node tools/check-web.cjs --catalog
```

The first check tests browser input, camera movement, scenario play and saved history. The editor check reconstructs scenarios from blank drafts. The catalog check compares browser exports against the [shipped JSON files](../scenarios/). Follow the [authoring instructions](../AGENTS.md) for every scenario change.

For a specific check, pass one flag at a time to `node tools/check-web.cjs`, for example `node tools/check-web.cjs --transfer`.

| Flags | Coverage |
| --- | --- |
| `--editor`, `--catalog` | Launch scenarios, edit, save, share and compare exports |
| `--coach`, `--transfer` | Guided prompts, repeating one objective and retesting |
| `--field`, `--fleet`, `--roster` | Live combat, transport and unit types |
| `--miners`, `--garrison`, `--deposit` | Worker selection, shelter and resource drop-off |
| `--towns`, `--hud` | Two Town Centers, queues, population blocks and camera settings |
| `--picker`, `--menus`, `--cues` | Scenario selection, text sizing, cursors and exits |
| `--startup`, `--files` | Loading, profile persistence, discovery and manual import |

Set `TRAINER_URL` to a deployed HTTPS URL including the trailing slash to run the web check there. Set `WEB_SHOTS` to a directory to save screenshots. Canvas captures omit the system pointer. Frame rates use browser animation callbacks and WebGL clears. To check whether a reserved shortcut reaches the game, use [Find by key](controls.md#troubleshooting) in a real browser window.

## Project structure

[practice.gd](../src/practice.gd) runs the field simulation. [match_run.gd](../src/match_run.gd) manages deadlines, raids and results. [authored_match.gd](../src/authored_match.gd) runs editor scenarios and [isolate.gd](../src/isolate.gd) reconstructs an objective for repetition. Scenario IDs persist in history. ID 8 is reserved for free practice.

Godot stores the active profile, settings and history in `user://practice.json` in browser storage. To regenerate `src/aoe_stats.gd` from the [pinned unit data](simulation.md), run `python3 tools/import_stats.py`.

## Deployment

For a public site, serve the contents of `dist/web/` on a static HTTPS host or upload `dist/aoe4-trainer-web.zip` to a host that unpacks archives. Serve the site as a top-level page, with `application/wasm` for the WASM file. Enable gzip or Brotli on WASM, JavaScript and PCK files to reduce initial transfer. Revalidate the files on each visit because Godot reuses file names across releases. This build runs on one thread and needs no backend, account system or isolation headers.

Web startup caches the engine and game data separately under their SHA-256 hashes. A new game build can reuse an unchanged engine. Browser storage restrictions, eviction or closing a private session can require a fresh download. When local Brotli is available, the publisher prepares a quality 11 compressed engine and verifies it against the export. The cached compressed copy stays in `.tools/brotli/` and the server still prepares gzip.

For updates to the configured Caddy server, use `tools/publish-web.sh SSH_HOST` after exporting and testing. The server needs an existing `/srv/aoe4-practice/current` symlink pointing to a release, plus rsync, bash, gzip, node and sudo access. The script verifies the archive, reuses unchanged files, compresses changed assets and switches the symlink. Caddy serves the new files without a restart. Previous releases remain available for rollback.

## References

- [Player struggles and drill priorities by rank](../research/player-practice.md)
- [Recorded gameplay compared with AoE IV mechanics](../research/simulator-comparison.md)
- [Interface audit and changes](../research/ui-audit.md)
