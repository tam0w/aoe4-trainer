#!/bin/bash
# Publish a verified export to an existing Caddy site rooted at
# /srv/aoe4-practice/current. Requires bash, gzip, node, rsync and sudo on the VPS.
set -euo pipefail
cd "$(dirname "$0")/.."
host=${1:?Provide the SSH host configured for this trainer}
stage=$(ssh -o BatchMode=yes "$host" 'umask 077; mktemp -d /tmp/aoe4-upload.XXXXXXXX')
[[ "$stage" =~ ^/tmp/aoe4-upload\.[[:alnum:]]{8}$ ]]
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"; ssh -o BatchMode=yes "$host" "rm -rf -- $stage"' EXIT
# Only files in the release archive may be published.
python3 - "$tmp" <<'PY'
from pathlib import Path
import sys, zipfile
out=Path(sys.argv[1])
with zipfile.ZipFile('dist/tam0w-AoE4-practice-web.zip') as z:
    assert {'index.html','index.pck','index.wasm','index.js','practice.js'} <= set(z.namelist())
    for name in z.namelist():
        assert Path(name).name==name and name.endswith(('.html','.js','.css','.png','.webp','.woff2','.wasm','.pck'))
        data=z.read(name)
        assert data==(Path('dist/web')/name).read_bytes()
        (out/name).write_bytes(data)
PY
# Include the verified compression result in the release checksum, when available.
if command -v brotli >/dev/null; then tools/compress-engine.sh "$tmp"; fi
(cd "$tmp" && sha256sum -- * > MANIFEST)
rsync -r --checksum --copy-dest=/srv/aoe4-practice/current -e 'ssh -o BatchMode=yes' "$tmp/" "$host:$stage/"
ssh -o BatchMode=yes "$host" "cd '$stage' && bash -se" <<'REMOTE'
set -euo pipefail
sha256sum -c MANIFEST
root=/srv/aoe4-practice
version=$(sha256sum MANIFEST | cut -c1-16)
release="$root/releases/$version"
previous=$(readlink -f "$root/current")
[ -d "$previous" ]
if [ "$release" = "$previous" ]; then echo "Already live: $version"; exit 0; fi
for file in *.js *.wasm *.html *.pck *.css; do
    if [[ "$file" == index.wasm && -f "$file.br" ]]; then
        gzip -nc -6 "$file" > "$file.gz"
    elif cmp -s "$file" "$previous/$file" && [ -f "$previous/$file.gz" ]; then
        cp "$previous/$file.gz" .
        if [ -f "$previous/$file.br" ]; then cp "$previous/$file.br" .; fi
    else
        gzip -nc -6 "$file" > "$file.gz"
        nice -n 15 node - "$file" <<'JS'
const fs=require('node:fs'), z=require('node:zlib');
const name=process.argv[2], buf=fs.readFileSync(name);
const blob=z.brotliCompressSync(buf,{params:{[z.constants.BROTLI_PARAM_QUALITY]:9}});
if (!z.brotliDecompressSync(blob).equals(buf)) throw new Error(name);
if (blob.length<fs.statSync(name+'.gz').size) fs.writeFileSync(name+'.br',blob);
JS
    fi
done
if [ ! -d "$release" ]; then
    temp=$(sudo -n mktemp -d "$root/releases/staging.XXXXXXXX")
    sudo -n install -m 644 -- *.html *.png *.webp *.woff2 *.pck *.js *.css *.wasm *.gz *.br "$temp/"
    sudo -n chmod 755 "$temp"
    sudo -n mv -T "$temp" "$release"
fi
(cd "$release" && sha256sum --quiet -c "$OLDPWD/MANIFEST")
sudo -n -u caddy test -r "$release/index.html"
sudo -n ln -s "$release" "$root/.next-$version-$$"
sudo -n mv -Tf "$root/.next-$version-$$" "$root/current"
echo "Published $release. Previous release $previous"
REMOTE
