#!/bin/sh
# Sourced by startplasma (X11 and Wayland) BEFORE KWin and plasmashell launch.
# This is the canonical, reliable place to set Plasma session environment — more
# dependable than /etc/environment, which relies on PAM reading it during
# autologin.
#
# In virtual machines without working hardware OpenGL (e.g. VMware with
# "Accelerate 3D graphics" disabled), KWin's GL compositor fails to start. That
# leaves a black desktop with only an unmanaged top-level window visible (the
# welcome dialog) whose buttons don't respond, because no window manager is
# routing input. Forcing Mesa's llvmpipe software renderer and the software Qt
# Quick backend lets KWin and plasmashell come up so the desktop actually works.
# Bare metal is left untouched on hardware OpenGL.
if systemd-detect-virt --vm -q 2>/dev/null && [ "${LIBGL_ALWAYS_SOFTWARE:-1}" != "0" ]; then
    # Software OpenGL + software Qt Quick for anything that still uses GL/QML.
    export LIBGL_ALWAYS_SOFTWARE=1
    export QT_QUICK_BACKEND=software

    # Belt-and-suspenders for X11 sessions in VMs without usable GLX: disable
    # KWin compositing only when running X11 (Wayland KWin requires compositing)
    # and mark the block so bare-metal migration can distinguish it.
    if [ "${XDG_SESSION_TYPE:-}" = "x11" ]; then
        kwinrc="${XDG_CONFIG_HOME:-$HOME/.config}/kwinrc"
        kwinrc_dir="$(dirname "$kwinrc")"
        if [ -L "$kwinrc" ] || [ -L "$kwinrc_dir" ]; then
            echo "Security error: $kwinrc or parent directory is a symlink. Aborting." >&2
        elif ! grep -q '^\[Compositing\]' "$kwinrc" 2>/dev/null; then
            mkdir -p "$kwinrc_dir"
            printf '\n[Compositing]\nEnabled=false\n' >> "$kwinrc"
        fi
    fi
fi
