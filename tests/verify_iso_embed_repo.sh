#!/bin/bash
# Regression gate for the offline-repo embedding step of the ISO build.
#
# Every default `sudo ./build.sh` embeds the offline install repo through
# tools/embed-install-repo.sh. That script used `xorriso -return_with SORRY 1`,
# but xorriso accepts only 0 or 32-63 as the exit value and rejected the whole
# invocation before opening the image, so a local build could never finish
# while CI (which passes --no-offline-repo) stayed green.
set -euo pipefail

EMBED="tools/embed-install-repo.sh"
BUILD="build.sh"
PACSTRAP="profile/airootfs/usr/local/bin/neos-pacstrap"

fail() {
    echo "[FAIL] $1"
    exit 1
}

echo "Verifying offline install-repo embedding ($EMBED)..."

[[ -f "$EMBED" ]] || fail "Missing $EMBED"
grep -q 'bash tools/embed-install-repo.sh' "$BUILD" \
    || fail "build.sh no longer calls $EMBED"
echo "  [PASS] build.sh invokes the embedder"

mapfile -t RETURNS < <(grep -hoE -- '-return_with[[:space:]]+[A-Z]+[[:space:]]+[0-9]+' "$EMBED" || true)
for entry in "${RETURNS[@]:-}"; do
    [[ -n "$entry" ]] || continue
    value="${entry##* }"
    if (( value != 0 && (value < 32 || value > 63) )); then
        fail "xorriso -return_with exit value $value is invalid (allowed: 0 or 32-63)"
    fi
done
echo "  [PASS] xorriso -return_with exit values are valid"

# Literal patterns from the embedder: the expansions must NOT happen here.
# shellcheck disable=SC2016
grep -q -- '-map "$repo" /neos/pkg' "$EMBED" \
    || fail "The install repo is no longer embedded at /neos/pkg"
echo "  [PASS] install repo is embedded at /neos/pkg"

grep -q '^LOCAL_REPO=/run/archiso/bootmnt/neos/pkg$' "$PACSTRAP" \
    || fail "neos-pacstrap no longer reads the repo from /run/archiso/bootmnt/neos/pkg"
echo "  [PASS] neos-pacstrap reads the embedded repo path"

# shellcheck disable=SC2016
grep -q 'mv -f -- "$tmp/new.iso" "$iso"' "$EMBED" \
    || fail "The embedded ISO is no longer moved into place after verification"
echo "  [PASS] embedded ISO replaces the staged image only after verification"

grep -q 'require_tool python3 python' "$BUILD" \
    || fail "build.sh no longer checks for python3 before the offline repo step"
echo "  [PASS] build.sh declares the python3 dependency of the offline repo step"

echo "Offline install-repo embedding checks passed."
