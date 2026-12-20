#!/bin/sh
# Build a static site with Godot 4.8 plus its official release templates.
set -eu
cd "$(dirname "$0")/.."
if [ -z "${GODOT:-}" ]; then
    if [ -x .tools/godot ]; then GODOT="$PWD/.tools/godot"; else GODOT=godot; fi
fi
version=$("$GODOT" --version)
case "$version" in
    4.8.stable.*) ;;
    *) echo "Expected Godot 4.8 stable, found $version" >&2; exit 1 ;;
esac

# Prefer a local cache, otherwise let the editor locate its installed templates.
template=web_nothreads_release.zip
if [ -f ".tools/$template" ]; then
    export XDG_DATA_HOME="$PWD/.tools/build-data"
    templates="$XDG_DATA_HOME/godot/export_templates/4.8.stable"
    mkdir -p "$templates"
    ln -sf "$PWD/.tools/$template" "$templates/$template"
fi

mkdir -p dist
touch dist/.gdignore
stage=$(mktemp -d dist/.site.XXXXXX)
trap 'rm -rf "$stage"' EXIT
cp web/practice.js web/setup.webp web/manrope.woff2 tools/web-loading.css "$stage/"
cat web/guide.js web/editor.js >> "$stage/practice.js"
cat web/editor.css web/guide.css >> "$stage/web-loading.css"
"$GODOT" --headless --import
"$GODOT" --headless --export-release Web "$stage/index.html"

"$GODOT" --headless -s tools/export-menu.gd -- "$PWD/$stage/catalog.json"

# Package only this build's generated files. Keep the zip root ready to serve.
python3 - "$stage" <<'PY'
from pathlib import Path
import sys, hashlib, json
import zipfile

site = Path(sys.argv[1])
html = (site / 'index.html').read_text()
html = html.replace("<title>tam0w’s AoE4 practice</title>", "<title>aoe4-trainer</title>")
assert "<title>aoe4-trainer</title>" in html
assert 'const GODOT_THREADS_ENABLED = false;' in html
assert 'src="practice.js"' in html and 'href="web-loading.css"' in html
# Inline the interactive picker before the blocking engine script. Keep
# the standard Godot progress, error and ready callbacks.
catalog = site / 'catalog.json'
setup = Path('web/find-files.js').read_text() + Path('web/setup.js').read_text().replace('/*CATALOG*/',catalog.read_text().replace('<',r'\u003c'))
picker = Path('web/loading.html').read_text() + '<script>' + setup + '</script>'
catalog.unlink()
assert "setStatusMode('hidden');" in html
html = html.replace("setStatusMode('hidden');", "window.PracticeSetup.started();")
html = html.replace('"focusCanvas":true', '"focusCanvas":false')
hashes = {n: hashlib.sha256((site / n).read_bytes()).hexdigest() for n in ('index.wasm','index.pck')}
assets = Path('web/assets.js').read_text().replace('/*HASHES*/',json.dumps(hashes))
charset = '<meta charset="utf-8">'
assert charset in html
html = html.replace(charset, charset + '<script>' + assets + '</script>')
# Change only the template's download hook, keeping streaming compilation and retries.
loader = site / 'index.js'
js = loader.read_text()
hook = 'return fetch(file).then(function (response)'
assert js.count(hook) == 1, "Review the new Godot web preloader"
loader.write_text(js.replace(hook,hook.replace('fetch(file)','window.practiceAsset(file)')))
start = html.index('<div id="status">')
end = html.index('<script src="index.js">',start)
html = html[:start] + picker + html[end:]
html = html.replace('statusProgress.max = total;', '''statusProgress.max = total;
					document.getElementById('percent').textContent = Math.floor(100 * current / total) + '%';
					if (current >= total) document.getElementById('phase').textContent = 'Starting game…';''')
html = html.replace('<link rel="stylesheet" href="web-loading.css">', '<style>' + (site / 'web-loading.css').read_text() + '</style>')
(site / 'index.html').write_text(html)
assert (site / 'index.wasm').read_bytes().startswith(b'\0asm')
pack = (site / 'index.pck').read_bytes()
for path in (b'scenarios/22.json', b'main.tscn.remap', b'src/main.gdc', b'NOTICE.txt', b'assets/icons/LICENSE.txt',
             b'assets/fonts/manrope-OFL.txt', b'assets/fonts/sourceserif4-OFL.txt'):
    assert path in pack, path
for path in (b'tests/test_', b'Titus.rkp', b'Dorf.rkp'):
    assert path not in pack, path

files = sorted(site.iterdir())
archive = site / 'aoe4-trainer-web.zip'
with zipfile.ZipFile(archive, 'w', zipfile.ZIP_DEFLATED) as out:
    for file in files:
        out.write(file, file.name)
destination = Path('dist/web')
destination.mkdir(exist_ok=True)
for file in files:
    file.replace(destination / file.name)
archive.replace(destination.parent / archive.name)
print(f'Built {destination}/index.html and dist/{archive.name}')
PY
