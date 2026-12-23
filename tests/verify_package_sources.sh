#!/bin/bash
# Gate for the ISO package lists and the repository-resolution preflight.
#
# mkarchiso only reports an unavailable package name after the airootfs
# bootstrap has started, so a single package that no configured repository
# publishes aborts a build that is already minutes into downloading. The last
# release merge added xf86-video-vmware, which the Arch repositories dropped
# and chaotic-aur does not carry, so every build would have failed with
# "target not found". tools/check-package-sources.sh is the online check that
# now runs before mkarchiso; this gate keeps the wiring and the lists sane.
set -euo pipefail

CHECK="tools/check-package-sources.sh"
BUILD="build.sh"
LIVE_LIST="profile/packages.x86_64"

fail() {
    echo "[FAIL] $1"
    exit 1
}

echo "Verifying ISO package sources..."

[[ -x "$CHECK" ]] || fail "Missing or non-executable $CHECK"
echo "  [PASS] $CHECK exists and is executable"

# shellcheck disable=SC2016  # the literal text is what build.sh must contain
grep -q 'bash tools/check-package-sources.sh --config "$BUILD_CONF"' "$BUILD" \
    || fail "build.sh no longer runs the package-source preflight"
echo "  [PASS] build.sh runs the preflight with the build configuration"

preflight_line="$(grep -n 'bash tools/check-package-sources.sh' "$BUILD" | head -1 | cut -d: -f1)"
mkarchiso_line="$(grep -n 'mkarchiso -v' "$BUILD" | head -1 | cut -d: -f1)"
[[ -n "$preflight_line" && -n "$mkarchiso_line" ]] || fail "Could not locate the preflight/mkarchiso calls in build.sh"
(( preflight_line < mkarchiso_line )) \
    || fail "The preflight must run before mkarchiso (fail before the bootstrap, not during it)"
echo "  [PASS] preflight runs before mkarchiso"

# xf86-video-vmware is AUR-only: it left the official repositories and neither
# chaotic-aur nor garuda publishes it, so listing it aborts every build.
if grep -qx 'xf86-video-vmware' "$LIVE_LIST"; then
    fail "xf86-video-vmware is not published by any configured repository (vmwgfx/modesetting covers VMware)"
fi
echo "  [PASS] live list has no package that the configured repositories dropped"

for list in "$LIVE_LIST" "profile/airootfs/etc/calamares/neos-packages.txt"; do
    [[ -f "$list" ]] || fail "Missing $list"
    dupes="$(grep -vE '^[[:space:]]*(#|$)' "$list" | sort | uniq -d)"
    [[ -z "$dupes" ]] || fail "Duplicate entries in $list: $(echo "$dupes" | tr '\n' ' ')"
    echo "  [PASS] $list has no duplicate entries"
done

if [[ "${NEOS_ONLINE_PKG_CHECK:-0}" == "1" ]]; then
    echo "  [INFO] NEOS_ONLINE_PKG_CHECK=1: resolving packages against the live repositories"
    bash "$CHECK" --config pacman-build.conf "$LIVE_LIST" \
        || fail "Package source resolution failed"
else
    echo "  [WARN] Skipping the online resolution check (set NEOS_ONLINE_PKG_CHECK=1 as root to run it)"
fi

echo "Package source checks passed."
