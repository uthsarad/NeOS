#!/bin/bash
# Verify the installed system boots into the GUI, and the boot splash is the
# NeOS logo with a pulsing progress indicator.
#
# - tty1 regression: the netinstalled system landed on a text console because
#   nothing set its default systemd target. The services-systemd module must set
#   graphical.target so it boots into SDDM/Plasma.
# - Boot splash: the Plymouth 'neos' theme shows the logo (logo.png from
#   tools/gen-logo.py --all) with three pulsing dots (dot.png from
#   tools/gen-brand-images.py) and handles the disk-unlock prompt.
# - No KDE splash: ksplash after SDDM login is disabled via skel ksplashrc so
#   the Plymouth splash is the only boot screen.
set -euo pipefail

SERVICES="profile/airootfs/etc/calamares/modules/services-systemd.conf"
SETTINGS="profile/airootfs/etc/calamares/settings.conf"
DESKTOP_CHECK="profile/airootfs/etc/calamares/modules/desktop-check.conf"
OVERLAY="profile/airootfs/etc/calamares/neos-overlay.txt"
SYSTEMD_DIR="profile/airootfs/etc/systemd/system"
THEME_DIR="profile/airootfs/usr/share/plymouth/themes/neos"
SCRIPT="$THEME_DIR/neos.script"
PLYMOUTH_DEFAULT="profile/airootfs/usr/share/plymouth/themes/default.plymouth"
PLYMOUTH_CONF="profile/airootfs/etc/plymouth/plymouthd.conf"
FAIL=0

echo "Verifying graphical boot target + boot splash..."

# 1. Installed system defaults to graphical.target (fixes boot-to-tty1).
SERVICES_CONTENT=""
if [[ -f "$SERVICES" ]]; then
    SERVICES_CONTENT=$(<"$SERVICES")
fi

if [[ "$SERVICES_CONTENT" =~ (^|$'\n')[[:space:]]*units: ]] && [[ "$SERVICES_CONTENT" =~ name:[[:space:]]*\"?graphical(\.target)?\"? ]] && [[ "$SERVICES_CONTENT" =~ action:[[:space:]]*\"?set-default\"? ]]; then
    echo "PASS: services-systemd sets default target to graphical"
else
    echo "[FAIL] services-systemd must set 'graphical.target' with action 'set-default' or it boots to tty1"; FAIL=1
fi
if [[ "$SERVICES_CONTENT" =~ name:[[:space:]]*\"?sddm\"? ]]; then
    echo "PASS: sddm display manager is enabled"
else
    echo "[FAIL] sddm is not enabled"; FAIL=1
fi

# The installed system must retain the graphical default and its display
# manager, not just the live ISO's systemd wiring.
INSTALLED_DEFAULT="$SYSTEMD_DIR/default.target"
if [[ -L "$INSTALLED_DEFAULT" && "$(readlink "$INSTALLED_DEFAULT")" == *"graphical.target" ]] \
    && grep -qxF "etc/systemd/system/default.target" "$OVERLAY"; then
    echo "PASS: installed system defaults to graphical.target through the overlay"
else
    echo "[FAIL] installed system does not preserve graphical.target in the overlay"; FAIL=1
fi

if [[ "$SERVICES_CONTENT" == *$'- name: "sddm"\n    action: "enable"'* ]]; then
    echo "PASS: Calamares enables SDDM on the installed system"
else
    echo "[FAIL] Calamares does not enable SDDM on the installed system"; FAIL=1
fi

# Keep the display-manager alias in the installed overlay as a safety net. If
# Calamares' service-enablement step is skipped, graphical.target still pulls
# SDDM in through Wants=display-manager.service instead of leaving a TTY.
if grep -qxF "etc/systemd/system/display-manager.service" "$OVERLAY"; then
    echo "PASS: installed overlay carries the display-manager.service alias"
else
    echo "[FAIL] installed overlay omits display-manager.service — a skipped enable step boots to tty1"; FAIL=1
fi

# A late VM display seat must not exhaust SDDM's default two-attempt limit and
# leave the machine on tty1 for the rest of the boot.
SDDM_LIMITS="profile/airootfs/etc/systemd/system/sddm.service.d/30-neos-start-limit.conf"
if [[ -f "$SDDM_LIMITS" ]] && grep -qx 'StartLimitBurst=5' "$SDDM_LIMITS" \
    && grep -qx 'RestartSec=2' "$SDDM_LIMITS" \
    && grep -qxF "etc/systemd/system/sddm.service.d/30-neos-start-limit.conf" "$OVERLAY"; then
    echo "PASS: SDDM retries a late display seat on live and installed systems"
else
    echo "[FAIL] SDDM start-limit drop-in missing or not in the installed overlay"; FAIL=1
fi

# A bare TTY login prompt is not a diagnosis. The console issue file tells the
# person what failed and how to recover, on the live medium and installed disk.
ISSUE_FILE="profile/airootfs/etc/issue"
if [[ -f "$ISSUE_FILE" ]] && grep -q 'neos-doctor' "$ISSUE_FILE" \
    && grep -q 'Safe Graphics' "$ISSUE_FILE" \
    && grep -qxF "etc/issue" "$OVERLAY"; then
    echo "PASS: console issue file explains graphical recovery and reaches installed systems"
else
    echo "[FAIL] $ISSUE_FILE missing recovery guidance or not in the installed overlay"; FAIL=1
fi

# The live probe must leave the same guidance on tty1 when the desktop fails,
# not only in the serial log used by CI.
PROBE_SCRIPT="profile/airootfs/usr/local/bin/neos-boot-probe"
if grep -q '/dev/tty1' "$PROBE_SCRIPT" && grep -q 'neos-doctor' "$PROBE_SCRIPT"; then
    echo "PASS: live boot probe writes a recovery message to tty1"
else
    echo "[FAIL] $PROBE_SCRIPT does not write a recovery message to tty1"; FAIL=1
fi

if grep -Fq -- "- id:       desktopcheck" "$SETTINGS" \
    && grep -Fq -- "- shellprocess@desktopcheck" "$SETTINGS" \
    && grep -Fq 'systemctl get-default)\" = graphical.target' "$DESKTOP_CHECK" \
    && grep -Fq 'systemctl is-enabled --quiet sddm.service' "$DESKTOP_CHECK"; then
    echo "PASS: installer validates graphical target and SDDM before finishing"
else
    echo "[FAIL] installer does not validate the installed graphical desktop"; FAIL=1
fi

# Read script content once to avoid repeated fork/exec overhead for substring checks
SCRIPT_CONTENT=""
if [[ -f "$SCRIPT" ]]; then
    SCRIPT_CONTENT=$(<"$SCRIPT")
fi

# 2. Boot splash (reports/v2026.10.03 Q7): the NeOS logo with a pulsing
#    progress indicator and a disk-unlock prompt. It replaced the cartoon cat
#    loader at the maintainer's request.
for asset in logo.png dot.png; do
    if [[ -f "$THEME_DIR/$asset" ]]; then
        echo "PASS: theme ships $asset"
    else
        echo "[FAIL] theme is missing $asset"; FAIL=1
    fi
    if [[ "$SCRIPT_CONTENT" == *"\"$asset\""* ]]; then
        echo "PASS: neos.script uses $asset"
    else
        echo "[FAIL] neos.script does not load $asset"; FAIL=1
    fi
done
if [[ "$SCRIPT_CONTENT" == *'SetRefreshFunction'* ]]; then
    echo "PASS: progress indicator is animated"
else
    echo "[FAIL] neos.script has no refresh callback (static splash looks frozen)"; FAIL=1
fi
if [[ "$SCRIPT_CONTENT" == *'SetDisplayPasswordFunction'* ]]; then
    echo "PASS: disk-unlock prompt handled"
else
    echo "[FAIL] neos.script does not handle the LUKS passphrase prompt"; FAIL=1
fi
if [[ -n "$(find "$THEME_DIR" -maxdepth 1 -name 'cat-*.png' -print -quit)" ]] || [[ "$SCRIPT_CONTENT" == *'cat'*'.png'* ]]; then
    echo "[FAIL] retired cat loader assets are back"; FAIL=1
else
    echo "PASS: no cat loader assets"
fi

# Plymouth can otherwise fall back to an unrelated package/default splash
# even when the NeOS script and assets exist in the image.
if [[ -L "$PLYMOUTH_DEFAULT" && "$(readlink "$PLYMOUTH_DEFAULT")" == "neos/neos.plymouth" ]] \
    && grep -qxF "Theme=neos" "$PLYMOUTH_CONF" \
    && grep -qxF "usr/share/plymouth/themes/default.plymouth" "$OVERLAY" \
    && grep -qxF "etc/plymouth/plymouthd.conf" "$OVERLAY" \
    && grep -qxF "usr/share/plymouth/themes/neos/logo.png" "$OVERLAY" \
    && grep -qxF "usr/share/plymouth/themes/neos/neos.script" "$OVERLAY"; then
    echo "PASS: live and installed systems select the NeOS Plymouth splash"
else
    echo "[FAIL] NeOS Plymouth theme is not selected and preserved in the install overlay"; FAIL=1
fi
# Every image the script loads must exist in the theme directory.
while IFS= read -r img; do
    if [[ ! -f "$THEME_DIR/$img" ]]; then
        echo "[FAIL] neos.script loads $img, which the theme does not ship"; FAIL=1
    fi
done < <(grep -oE 'Image\("[^"]+"\)' "$SCRIPT" | sed -E 's/Image\("([^"]+)"\)/\1/')

# 3b. The KDE/Plasma login splash (ksplash) is disabled — the Plymouth splash
#     is the only boot screen users see.
KSPLASHRC="profile/airootfs/etc/skel/.config/ksplashrc"
KSPLASHRC_CONTENT=""
if [[ -f "$KSPLASHRC" ]]; then
    KSPLASHRC_CONTENT=$(<"$KSPLASHRC")
fi

if [[ -f "$KSPLASHRC" ]] && [[ "$KSPLASHRC_CONTENT" == *$'\nEngine=none'* || "$KSPLASHRC_CONTENT" == 'Engine=none'* ]] && [[ "$KSPLASHRC_CONTENT" == *$'\nTheme=None'* || "$KSPLASHRC_CONTENT" == 'Theme=None'* ]]; then
    echo "PASS: ksplash disabled via skel ksplashrc (no KDE boot screen)"
else
    echo "[FAIL] $KSPLASHRC missing or does not disable ksplash"; FAIL=1
fi

# 4. The old animated-spinner assets must stay gone.
if [[ -n "$(find "$THEME_DIR" -maxdepth 1 -name 'spinner-*.png' -print -quit)" ]]; then
    echo "[FAIL] stale spinner-*.png assets still present in the theme"; FAIL=1
else
    echo "PASS: stale spinner assets removed"
fi
if [[ "$SCRIPT_CONTENT" == *'spinner'* ]]; then
    echo "[FAIL] neos.script still references removed spinner frames"; FAIL=1
else
    echo "PASS: neos.script has no stale spinner references"
fi

if [[ "$FAIL" -ne 0 ]]; then
    echo "Boot/GUI verification FAILED."
    exit 1
fi
echo "Boot/GUI verification passed!"
