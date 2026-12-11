#!/bin/bash
# Verify multi-feature upstream manifest (tools/upstreams.json) and helper
# script (tools/neos-upstreams.sh) without requiring network access.
set -euo pipefail

cd "$(dirname "$0")/.."

MANIFEST="tools/upstreams.json"
SCRIPT="tools/neos-upstreams.sh"
FAIL=0

echo "Verifying NeOS multi-feature upstream tracking..."

for f in "$MANIFEST" "$SCRIPT"; do
    if [[ ! -f "$f" ]]; then
        echo "[FAIL] Missing $f"
        FAIL=1
    fi
done
if [[ ! -x "$SCRIPT" ]]; then
    echo "[FAIL] $SCRIPT is not executable"
    FAIL=1
fi
(( FAIL )) && exit 1

python3 - "$MANIFEST" <<'PY'
import json
import pathlib
import re
import sys

manifest = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))
assert manifest.get("schema_version") == 1, "unexpected schema_version"
upstreams = manifest.get("upstreams", [])
assert len(upstreams) >= 4, "expected zeroair, iphone-mirror, shairport-sync, and nekodrop"

names = set()
remotes = set()
sha_re = re.compile(r"^[0-9a-f]{40}$")
for item in upstreams:
    for key in ("name", "remote", "repo", "url", "branch", "pinned_commit", "license", "mode"):
        assert item.get(key), f"missing {key} in {item}"
    assert item["name"] not in names, f"duplicate name {item['name']}"
    assert item["remote"] not in remotes, f"duplicate remote {item['remote']}"
    assert item["remote"].startswith("upstream-"), f"remote must start with upstream-: {item['remote']}"
    assert item["url"].startswith("https://github.com/"), f"unexpected url: {item['url']}"
    assert sha_re.match(item["pinned_commit"]), f"invalid 40-char sha for {item['name']}"
    names.add(item["name"])
    remotes.add(item["remote"])
    if item["mode"] == "fetch-only-windows-project":
        assert item["name"] == "nekodrop", f"unexpected Windows-only fetch target: {item['name']}"
        assert item["target_paths"] == ["tools/nekodrop"], "unexpected NekoDrop target path"
    else:
        for rel in item.get("target_paths", []) + item.get("overlay_paths", []):
            assert pathlib.Path(rel).exists(), f"missing path {rel} referenced by {item['name']}"

for expected in ("zeroair", "iphone-mirror", "shairport-sync", "nekodrop"):
    assert expected in names, f"missing expected upstream: {expected}"

nekodrop = next(item for item in upstreams if item["name"] == "nekodrop")
assert nekodrop["remote"] == "upstream-nekodrop"
assert nekodrop["repo"] == "zheznanohana/nekodrop"
assert nekodrop["url"] == "https://github.com/zheznanohana/nekodrop.git"
assert nekodrop["branch"] == "main"
assert nekodrop["pinned_commit"] == "b8173a9ac5766c9a1c46d295ccb93404c7dcbef2"
assert nekodrop["license"] == "GPL-2.0"
assert nekodrop["mode"] == "fetch-only-windows-project"
assert not pathlib.Path("tools/nekodrop").exists(), "Windows-only source must not be vendored"

print(f"  [PASS] {len(upstreams)} feature upstreams validated in tools/upstreams.json")
PY

HELP_OUT="$(bash "$SCRIPT" --help)"
LIST_OUT="$(bash "$SCRIPT" list)"
if [[ "$HELP_OUT" == *"Usage: tools/neos-upstreams.sh"* ]] \
    && [[ "$LIST_OUT" == *"upstream-zeroair"* ]] \
    && [[ "$LIST_OUT" == *"upstream-iphone-mirror"* ]] \
    && [[ "$LIST_OUT" == *"upstream-shairport"* ]] \
    && [[ "$LIST_OUT" == *"upstream-nekodrop"* ]]; then
    echo "  [PASS] tools/neos-upstreams.sh --help and list work"
else
    echo "[FAIL] tools/neos-upstreams.sh CLI output unexpected"
    FAIL=1
fi

# Verify setup-remotes configures fetch-only remotes (pushurl=DISABLED) in an isolated temp repo
TMP_REPO="$(mktemp -d)"
trap 'rm -rf "$TMP_REPO"' EXIT
git init -q "$TMP_REPO"
mkdir -p "$TMP_REPO/tools"
cp "$SCRIPT" "$TMP_REPO/tools/neos-upstreams.sh"
cp "$MANIFEST" "$TMP_REPO/tools/upstreams.json"
bash "$TMP_REPO/tools/neos-upstreams.sh" setup-remotes >/dev/null
for rem in upstream-zeroair upstream-iphone-mirror upstream-shairport upstream-nekodrop; do
    push_url="$(git -C "$TMP_REPO" remote get-url --push "$rem")"
    if [[ "$push_url" != "DISABLED" ]]; then
        echo "[FAIL] remote $rem pushurl is '$push_url' (expected DISABLED)"
        FAIL=1
    fi
done
(( FAIL )) || echo "  [PASS] setup-remotes sets pushurl=DISABLED for all feature remotes"

if (( FAIL )); then
    echo "[FAIL] Multi-feature upstream verification failed."
    exit 1
fi
echo "[PASS] Multi-feature upstream tracking verified."
