#!/bin/bash
# Verify the LIVE environment is wired to boot into the graphical session.
# Without graphical.target.wants/sddm.service the system reaches graphical.target
# but never starts SDDM, leaving the tty1 getty prompt as the only interface.
set -euo pipefail

SYSDIR="profile/airootfs/etc/systemd/system"
GRUB="profile/grub/grub.cfg"
SYSLINUX="profile/syslinux/archiso_sys.cfg"
PXE="profile/syslinux/archiso_pxe.cfg"
FAIL=0

echo "Verifying live graphical boot wiring..."

# 1. graphical.target.wants/sddm.service must exist so SDDM is started
#    when the live system reaches graphical.target.
SDDM_WANT="$SYSDIR/graphical.target.wants/sddm.service"
if [[ -L "$SDDM_WANT" ]]; then
    target=$(readlink "$SDDM_WANT")
    if [[ "$target" == */sddm.service ]]; then
        echo "  [PASS] graphical.target.wants/sddm.service -> $target"
    else
        echo "[FAIL] $SDDM_WANT points to '$target', not the SDDM service"; FAIL=1
    fi
else
    echo "[FAIL] $SDDM_WANT missing — live ISO boots to TTY instead of SDDM"; FAIL=1
fi

# 2. default.target must point to graphical.target
DEFAULT="$SYSDIR/default.target"
if [[ -L "$DEFAULT" ]]; then
    target=$(readlink "$DEFAULT")
    if [[ "$target" == *"graphical.target" ]]; then
        echo "  [PASS] default.target -> $target"
    else
        echo "[FAIL] default.target points to '$target', must be graphical.target"; FAIL=1
    fi
else
    echo "[FAIL] $DEFAULT missing — the live rootfs must still define its default target"; FAIL=1
fi

# The live kernel cmdline must request the graphical unit explicitly. The
# rootfs default.target is still configured above, but this makes the actual
# ISO boot independent of image-building defaults or a replaced default link.
for config in "$GRUB" "$SYSLINUX" "$PXE"; do
    entries=0
    while IFS= read -r line; do
        if [[ "$line" =~ ^[[:space:]]*linux[[:space:]]+/neos/boot/ ]] \
            || [[ "$line" == APPEND\ archisobasedir=* ]]; then
            entries=$((entries + 1))
            if [[ "$line" != *"systemd.unit=graphical.target"* ]]; then
                echo "[FAIL] $config boot entry omits systemd.unit=graphical.target: $line"
                FAIL=1
            fi
        fi
    done < "$config"
    if (( entries == 0 )); then
        echo "[FAIL] no live kernel command lines found in $config"; FAIL=1
    else
        echo "  [PASS] all $entries live boot entries in $config explicitly select graphical.target"
    fi
done

# 3. SDDM autologin must be configured for liveuser
AUTOLOGIN="profile/airootfs/etc/sddm.conf.d/autologin.conf"
if grep -q "User=liveuser" "$AUTOLOGIN" && grep -qx "Session=xfce" "$AUTOLOGIN"; then
    echo "[PASS] SDDM autologin configured for liveuser / xfce fallback"
else
    echo "[FAIL] $AUTOLOGIN must set User=liveuser and Session=xfce"; FAIL=1
fi
if grep -qx 'Relogin=true' "$AUTOLOGIN"; then
    echo "[PASS] SDDM returns to the greeter if the live session crashes"
else
    echo "[FAIL] $AUTOLOGIN must set Relogin=true so a crashed session does not leave tty1"; FAIL=1
fi

# 4. customize_airootfs.sh must exist — this script pre-creates liveuser
#    inside the archiso chroot at build time so the user is baked into the
#    squashfs. Without it, liveuser must be created at runtime by
#    neos-liveuser-setup.service; any failure in that service leaves SDDM
#    with no autologin target and drops the live session to TTY.
CUSTOMIZE="profile/airootfs/root/customize_airootfs.sh"
if [[ -f "$CUSTOMIZE" ]] && grep -q "useradd" "$CUSTOMIZE" && grep -q "liveuser" "$CUSTOMIZE"; then
    echo "[PASS] customize_airootfs.sh present and creates liveuser at build time"
else
    echo "[FAIL] $CUSTOMIZE missing or does not create liveuser — live session will be unreliable"; FAIL=1
fi

# 5. neos-liveuser-setup.service must run before the display manager.
SERVICE="$SYSDIR/neos-liveuser-setup.service"
if grep -q "Before=.*sddm\.service" "$SERVICE"; then
    echo "[PASS] neos-liveuser-setup.service runs Before=sddm.service"
else
    echo "[FAIL] neos-liveuser-setup.service missing Before=sddm.service"; FAIL=1
fi

# SDDM must pull in the live account setup even when started directly, but a
# runtime setup failure must not take the display manager down with it.
DROPIN="$SYSDIR/sddm.service.d/20-live-session.conf"
if grep -qx 'Wants=neos-liveuser-setup.service' "$DROPIN" \
    && ! grep -qx 'Requires=neos-liveuser-setup.service' "$DROPIN"; then
    echo "[PASS] live SDDM wants (but does not require) persistent account setup"
else
    echo "[FAIL] $DROPIN must use Wants=, not Requires=, for neos-liveuser-setup.service"; FAIL=1
fi
grep -qx 'RemainAfterExit=yes' "$SERVICE"
echo "[PASS] live account setup remains a persistent oneshot"

# 6. A live-only fallback must start Xfce if SDDM never produces a display.
FALLBACK_SERVICE="$SYSDIR/neos-live-fallback.service"
FALLBACK_WANT="$SYSDIR/graphical.target.wants/neos-live-fallback.service"
FALLBACK_SCRIPT="profile/airootfs/usr/local/bin/neos-live-fallback"
if [[ -f "$FALLBACK_SERVICE" && -L "$FALLBACK_WANT" && -x "$FALLBACK_SCRIPT" ]] \
    && grep -qx 'Type=simple' "$FALLBACK_SERVICE" \
    && grep -qx 'After=sddm.service neos-liveuser-setup.service' "$FALLBACK_SERVICE" \
    && grep -qx 'WantedBy=graphical.target' "$FALLBACK_SERVICE" \
    && grep -q 'startxfce4' "$FALLBACK_SCRIPT"; then
    echo "[PASS] live graphical fallback starts Xfce when SDDM cannot"
else
    echo "[FAIL] live graphical fallback is missing or not wired into graphical.target"; FAIL=1
fi
if grep -q 'neos-live-fallback' tools/gen-manifests.sh; then
    echo "[PASS] live graphical fallback is excluded from installed systems"
else
    echo "[FAIL] tools/gen-manifests.sh does not exclude the live fallback"; FAIL=1
fi
for pkg in xorg-xauth xorg-xinit; do
    if grep -qx "$pkg" profile/packages.x86_64; then
        echo "  [PASS] live image ships $pkg for the X11 fallback"
    else
        echo "[FAIL] live image is missing $pkg for the X11 fallback"; FAIL=1
    fi
done

# Keep both explicit live-session choices and Calamares' final install prompt.
WELCOME_APP="profile/airootfs/usr/local/bin/neos-welcome-app"
WELCOME_AUTOSTART="profile/airootfs/etc/xdg/autostart/neos-welcome-app.desktop"
CALAMARES_SETTINGS="profile/airootfs/etc/calamares/settings.conf"
PARTITION_CONFIG="profile/airootfs/etc/calamares/modules/partition.conf"
if grep -q "make_button('Try NeOS'" "$WELCOME_APP" \
    && grep -q "make_button('Install NeOS'" "$WELCOME_APP" \
    && grep -q 'neos-welcome-app' "$WELCOME_AUTOSTART"; then
    echo "[PASS] live welcome offers Try NeOS and Install NeOS automatically"
else
    echo "[FAIL] live welcome must autostart with both Try NeOS and Install NeOS"; FAIL=1
fi
if grep -qx 'prompt-install: true' "$CALAMARES_SETTINGS" \
    && grep -qx 'initialPartitioningChoice: erase' "$PARTITION_CONFIG"; then
    echo "[PASS] Calamares retains the pre-install confirmation and partition review"
else
    echo "[FAIL] Calamares confirmation or partition-choice default changed"; FAIL=1
fi

if [[ "$FAIL" -ne 0 ]]; then
    echo "Live graphical target verification FAILED."
    exit 1
fi
echo "Live graphical target verification passed!"
