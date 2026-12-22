#!/bin/bash
set -e

# Load file content once to eliminate repeated fork/exec overhead

verify_service() {
    local SERVICE_FILE="$1"
    echo "Verifying service hardening in $SERVICE_FILE..."

    # Skip symlinks
    if [ -L "$SERVICE_FILE" ]; then
        echo "[INFO] Skipping symlink $SERVICE_FILE"
        return 0
    fi

    # Exempt units that perform system-level account/setup work and therefore
    # cannot run under ProtectSystem=strict / ProtectHome / NoNewPrivileges.
    # neos-liveuser-setup runs `useradd -m` + `sudo -u` and must write /etc and
    # /home; sandboxing it silently breaks live autologin (no user is created).
    case "${SERVICE_FILE##*/}" in
        neos-liveuser-setup.service)
            # Regression guard (inverse check): an upstream merge once re-added
            # sandboxing to this unit and silently broke live boot. Fail loudly
            # if any sandboxing directive reappears. Comment lines are ignored —
            # the unit's own comments name the forbidden directives.
            CONTENT=$(grep -v '^[[:space:]]*#' "$SERVICE_FILE")
            for directive in ProtectSystem ProtectHome PrivateTmp NoNewPrivileges; do
                if [[ "$CONTENT" == *"$directive="* ]]; then
                    echo "[FAIL] $SERVICE_FILE contains $directive= — sandboxing this unit breaks live autologin (it must write /etc and /home)"
                    return 1
                fi
            done
            echo "[PASS] $SERVICE_FILE verified unsandboxed (account-setup unit, must not be sandboxed)"
            return 0
            ;;
        neos-autoupdate.service)
            # System-wide package updater (`pacman -Syu` + libalpm hooks + `snapper`):
            # ProtectSystem=strict mounts /.snapshots read-only and blocks rootfs
            # upgrades, and NoNewPrivileges=yes / narrow CapabilityBoundingSet
            # breaks `alpm` DownloadUser privilege drops and `runuser` desktop
            # notifications. Require safe isolation directives instead.
            CONTENT=$(grep -v '^[[:space:]]*#' "$SERVICE_FILE")
            for forbidden in ProtectSystem=strict NoNewPrivileges=yes; do
                if [[ "$CONTENT" == *"$forbidden"* ]]; then
                    echo "[FAIL] $SERVICE_FILE contains $forbidden — breaks snapper /.snapshots writes and pacman privilege drops"
                    return 1
                fi
            done
            for required in "PrivateTmp=yes" "ProtectHome=read-only" "RestrictRealtime=yes" "LockPersonality=yes" "RestrictAddressFamilies="; do
                if [[ "$CONTENT" == *"$required"* ]]; then
                    echo "  [PASS] $required found"
                else
                    echo "[FAIL] $SERVICE_FILE missing $required"
                    return 1
                fi
            done
            return 0
            ;;
        neos-live-fallback.service)
            # Starts Xorg and `su - liveuser` when SDDM cannot. ProtectHome,
            # PrivateTmp and NoNewPrivileges hide /home, hide the X11 socket and
            # break the setuid transition; ProtectSystem=strict makes /run/user
            # and /var/log read-only. Require the isolation it can keep.
            CONTENT=$(grep -v '^[[:space:]]*#' "$SERVICE_FILE")
            for forbidden in ProtectSystem=strict ProtectHome=yes ProtectHome=read-only PrivateTmp=yes NoNewPrivileges=yes; do
                if [[ "$CONTENT" == *"$forbidden"* ]]; then
                    echo "[FAIL] $SERVICE_FILE contains $forbidden — breaks the Xorg/su live fallback"
                    return 1
                fi
            done
            for required in "ProtectSystem=full" "ProtectKernelTunables=yes" "ProtectControlGroups=yes" "RestrictRealtime=yes"; do
                if [[ "$CONTENT" == *"$required"* ]]; then
                    echo "  [PASS] $required found"
                else
                    echo "[FAIL] $SERVICE_FILE missing $required"
                    return 1
                fi
            done
            return 0
            ;;
    esac

    CONTENT=$(<"$SERVICE_FILE")

    # Check for ProtectSystem=strict
    if [[ "$CONTENT" == *"ProtectSystem=strict"* ]]; then
        echo "  [PASS] ProtectSystem=strict found"
    else
        echo "[FAIL] ProtectSystem=strict NOT found"
        return 1
    fi

    # Check for ProtectHome=yes or read-only
    if [[ "$CONTENT" == *"ProtectHome=yes"* ]] || [[ "$CONTENT" == *"ProtectHome=read-only"* ]]; then
        echo "  [PASS] ProtectHome=yes or read-only found"
    else
        echo "[FAIL] ProtectHome=yes or read-only NOT found"
        return 1
    fi

    # Check for PrivateTmp=yes
    if [[ "$CONTENT" == *"PrivateTmp=yes"* ]]; then
        echo "  [PASS] PrivateTmp=yes found"
    else
        echo "[FAIL] PrivateTmp=yes NOT found"
        return 1
    fi

    # Check for NoNewPrivileges=yes
    if [[ "$CONTENT" == *"NoNewPrivileges=yes"* ]]; then
        echo "  [PASS] NoNewPrivileges=yes found"
    else
        echo "[FAIL] NoNewPrivileges=yes NOT found"
        return 1
    fi
}

SERVICES_DIR="profile/airootfs/etc/systemd/system/"

for service_file in "$SERVICES_DIR"neos-*.service; do
    if ! verify_service "$service_file"; then
        echo "Hardening verification failed for $service_file"
        kill -s TERM $$
    fi
done

echo "All security checks passed for all services!"
