#!/bin/bash
# Replace only the staged image, and only after checking its Rock Ridge paths.
set -euo pipefail
iso=${1:?expected staged ISO}
repo=${2:?expected repository directory}
[[ -s "$repo/neos.db" && -s "$repo/neos.db.tar.zst" ]] || { echo 'Missing offline database' >&2; exit 1; }
shopt -s nullglob
packages=("$repo"/*.pkg.tar.zst)
(( ${#packages[@]} )) || { echo 'Empty offline repository' >&2; exit 1; }
tmp=$(mktemp -d "$(dirname "$iso")/.embed.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
# xorriso only accepts 0 or 32-63 as the -return_with exit value; anything else
# (e.g. 1) is rejected before the image is opened, which aborted every offline
# build at this step.
xorriso -abort_on FAILURE -return_with SORRY 32 -indev "$iso" -outdev "$tmp/new.iso" \
    -map "$repo" /neos/pkg -boot_image any replay
bsdtar -tf "$tmp/new.iso" | sed 's|^\./||' > "$tmp/paths"
printf 'neos/pkg/%s\n' neos.db neos.db.tar.zst "${packages[@]##*/}" > "$tmp/expected"
LC_ALL=C sort -u "$tmp/expected" -o "$tmp/expected"
LC_ALL=C sort -u "$tmp/paths" -o "$tmp/paths"
LC_ALL=C comm -23 "$tmp/expected" "$tmp/paths" > "$tmp/missing"
if [[ -s $tmp/missing ]]; then
    cat "$tmp/missing" >&2
    echo 'Offline repository files missing from ISO' >&2
    exit 1
fi
mv -f -- "$tmp/new.iso" "$iso"
