#!/bin/bash
# Verify Shairport Sync (AirPlay 2 audio receiver) integration in NeOS.
set -euo pipefail

cd "$(dirname "$0")/.."

CONF="profile/airootfs/etc/neos/shairport-sync.conf"
USER_DROPIN="profile/airootfs/etc/systemd/user/shairport-sync.service.d/10-neos.conf"
SYS_DROPIN="profile/airootfs/etc/systemd/system/shairport-sync.service.d/10-neos.conf"
CLI_BIN="profile/airootfs/usr/local/bin/neos-shairport"
PACKAGES="profile/packages.x86_64"
PROFILEDEF="profile/profiledef.sh"
FAIL=0

echo "Verifying Shairport Sync integration in NeOS..."

for f in "$CONF" "$USER_DROPIN" "$SYS_DROPIN" "$CLI_BIN" "docs/architecture/APPLE_INTEROP.md"; do
    if [[ ! -f "$f" ]]; then
        echo "[FAIL] Missing required Shairport Sync file: $f"
        FAIL=1
    fi
done
(( FAIL )) || echo "  [PASS] all Shairport Sync config, drop-in, CLI, and doc files exist"

# Never ship package-owned /etc/shairport-sync.conf directly in airootfs
if [[ -e "profile/airootfs/etc/shairport-sync.conf" ]]; then
    echo "[FAIL] profile/airootfs/etc/shairport-sync.conf conflicts with Arch package shairport-sync"
    FAIL=1
else
    echo "  [PASS] no conflict with package-owned /etc/shairport-sync.conf"
fi

if grep -q 'output_backend = "pw"' "$CONF" && grep -q 'mdns_backend = "avahi"' "$CONF"; then
    echo "  [PASS] NeOS Shairport Sync config targets PipeWire (pw) and Avahi"
else
    echo "[FAIL] $CONF must configure output_backend = \"pw\" and mdns_backend = \"avahi\""
    FAIL=1
fi

for dropin in "$USER_DROPIN" "$SYS_DROPIN"; do
    if grep -q 'ExecStart=/usr/bin/shairport-sync -c /etc/neos/shairport-sync.conf' "$dropin"; then
        echo "  [PASS] $dropin points at /etc/neos/shairport-sync.conf"
    else
        echo "[FAIL] $dropin missing ExecStart for /etc/neos/shairport-sync.conf"
        FAIL=1
    fi
done

if [[ -x "$CLI_BIN" ]] && grep -q '\["/usr/local/bin/neos-shairport"\]="0:0:755"' "$PROFILEDEF"; then
    echo "  [PASS] neos-shairport executable and profiledef.sh permission entry verified"
else
    echo "[FAIL] neos-shairport missing executable bit or profiledef.sh 0:0:755 entry"
    FAIL=1
fi

for pkg in avahi nqptp nss-mdns shairport-sync; do
    if ! grep -qx "$pkg" "$PACKAGES"; then
        echo "[FAIL] missing Shairport Sync package '$pkg' in $PACKAGES"
        FAIL=1
    fi
done
(( FAIL )) || echo "  [PASS] all Shairport Sync Arch packages listed in $PACKAGES"

if grep -qi 'shairport-sync' README.md && grep -q 'mikebrady/shairport-sync' README.md; then
    echo "  [PASS] README.md references Shairport Sync"
else
    echo "[FAIL] README.md does not reference mikebrady/shairport-sync"
    FAIL=1
fi

HELP_OUT="$(NEOS_SHAIRPORT_CONF="$PWD/$CONF" bash "$CLI_BIN" --help)"
FW_OUT="$(NEOS_SHAIRPORT_CONF="$PWD/$CONF" bash "$CLI_BIN" firewall)"
STATUS_OUT="$(NEOS_SHAIRPORT_CONF="$PWD/$CONF" bash "$CLI_BIN" status)"
if [[ "$HELP_OUT" == *"Usage: neos-shairport"* ]] \
    && [[ "$FW_OUT" == *"7000/tcp"* ]] \
    && [[ "$STATUS_OUT" == *"(present)"* ]]; then
    echo "  [PASS] neos-shairport --help, firewall, and status commands work"
else
    echo "[FAIL] neos-shairport CLI output check failed"
    FAIL=1
fi

if (( FAIL )); then
    echo "[FAIL] Shairport Sync verification failed."
    exit 1
fi
echo "[PASS] Shairport Sync integration verified."
