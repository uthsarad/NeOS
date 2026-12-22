#!/bin/bash
# Exercise runtime helpers without touching the host's packages or disks.
# The extracted code consumes/sets these variables through eval; the sed pattern
# intentionally matches a literal shell variable.
# shellcheck disable=SC2016,SC2034,SC2154
set -euo pipefail
cd "$(dirname "$0")/.."

# Load only the notification function, avoiding the updater's root-only setup.
eval "$(sed -n '/^notify_users() {$/,/^}$/p' profile/airootfs/usr/local/bin/neos-autoupdate.sh)"
loginctl() { printf '1000 alice\n'; }
notify-send() { :; }
# Stub both runuser (preferred path) and sudo (fallback) so the test captures either.
runuser() { printf '%s\n' "$@"; }
sudo() { printf '%s\n' "$@"; }
actual=$(notify_users '-message with spaces' '-title' dialog-error critical)
# notify_users emits: runuser -u <user> -- env DBUS=... notify-send --icon= --urgency= -- <title> <msg>
expected=$(printf '%s\n' -u alice -- env DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus \
    notify-send --icon=dialog-error --urgency=critical -- '-title' '-message with spaces')
if [[ "$actual" != "$expected" ]]; then
    echo '[FAIL] update notification arguments are invalid'
    exit 1
fi
echo '[PASS] notification options precede -- and message arguments stay intact'

# Exercise complete scripts with temporary paths and stub commands.
if ! python3 -c "import yaml" >/dev/null 2>&1; then
    if [[ "${REQUIRE_TOOLS:-0}" == "1" ]]; then
        echo "[FAIL] PyYAML is required (REQUIRE_TOOLS=1) to run maintenance_runtime.py"
        exit 1
    fi
    echo "[WARN] PyYAML not installed — skipping maintenance_runtime.py (install python-yaml / python3-yaml)."
    exit 0
fi
python3 -B tests/maintenance_runtime.py
