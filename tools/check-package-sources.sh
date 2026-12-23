#!/bin/bash
# Verify that every package the ISO build installs is published in a repository
# the build is configured for. mkarchiso only reports an unresolvable name
# after the bootstrap has started, which wastes the whole package download and
# leaves a half-built work directory behind.
#
# Usage: sudo tools/check-package-sources.sh [--config FILE] [--official-only] [LIST...]
#   --config FILE    pacman configuration used by the build (default: pacman-build.conf)
#   --official-only  also fail for packages that only third-party repositories
#                    provide (chaotic-aur, garuda). A normal build tolerates
#                    those; use this to audit official coverage.
#   LIST             package list(s) to check (default: profile/packages.x86_64)
set -euo pipefail

CONFIG="pacman-build.conf"
OFFICIAL_ONLY=false
LISTS=()
OFFICIAL_REPOS="core extra multilib"

usage() {
    sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --config)        CONFIG="$2"; shift 2 ;;
        --official-only) OFFICIAL_ONLY=true; shift ;;
        -h|--help)       usage; exit 0 ;;
        -*)              echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
        *)               LISTS+=("$1"); shift ;;
    esac
done

if (( EUID != 0 )); then
    echo "Error: run as root; pacman must sync the configured databases." >&2
    exit 1
fi

if [[ ! -f "$CONFIG" ]]; then
    echo "Error: missing pacman configuration '$CONFIG' (generate it with tools/gen-build-conf.sh)." >&2
    exit 1
fi

(( ${#LISTS[@]} )) || LISTS=("profile/packages.x86_64")

tmp="$(mktemp)"
trap 'rm -f -- "$tmp"' EXIT

if ! pacman -Sy --config "$CONFIG" --noconfirm >/dev/null; then
    echo "Error: could not sync the repositories configured in '$CONFIG'." >&2
    echo "Check network access and the mirrors in profile/pacman.conf." >&2
    exit 1
fi
pacman -Sl --config "$CONFIG" | awk '{print $1, $2}' > "$tmp"

declare -A REPO_OF=()
declare -A PKG_GROUPS=()
while read -r repo package; do
    [[ -n "$package" ]] || continue
    if [[ -z "${REPO_OF[$package]:-}" ]]; then
        REPO_OF[$package]="$repo"
    fi
done < "$tmp"
while read -r group _members; do
    [[ -n "$group" ]] || continue
    PKG_GROUPS[$group]=1
done < <(pacman -Sg --config "$CONFIG" 2>/dev/null || true)

missing=()
third_party=()
duplicates=()

for list in "${LISTS[@]}"; do
    if [[ ! -f "$list" ]]; then
        echo "Error: missing package list '$list'." >&2
        exit 1
    fi
    total=0
    seen=" "
    while IFS= read -r raw; do
        name="${raw%%#*}"
        name="${name//[[:space:]]/}"
        [[ -n "$name" ]] || continue
        total=$((total + 1))
        if [[ "$seen" == *" $name "* ]]; then
            duplicates+=("$name  [$list]")
        fi
        seen+="$name "
        if [[ -n "${REPO_OF[$name]:-}" ]]; then
            case " $OFFICIAL_REPOS " in
                *" ${REPO_OF[$name]} "*) ;;
                *) third_party+=("$name (${REPO_OF[$name]})") ;;
            esac
        elif [[ -n "${PKG_GROUPS[$name]:-}" ]]; then
            continue
        else
            missing+=("$name  [$list]")
        fi
    done < "$list"
    echo "Checked $total package(s) from $list"
done

if (( ${#duplicates[@]} )); then
    echo "[WARN] ${#duplicates[@]} duplicate entr(y|ies) (harmless, but pacman reports them twice):"
    printf '  - %s\n' "${duplicates[@]}"
fi

if (( ${#third_party[@]} )); then
    if [[ $OFFICIAL_ONLY == true ]]; then
        echo "[FAIL] ${#third_party[@]} package(s) are only available outside the official repositories:"
    else
        echo "[WARN] ${#third_party[@]} package(s) come from third-party repositories enabled in profile/pacman.conf:"
    fi
    printf '  - %s\n' "${third_party[@]}"
    if [[ $OFFICIAL_ONLY == true ]]; then
        echo "Make each one official, or drop --official-only: the build itself accepts them."
        exit 1
    fi
fi

if (( ${#missing[@]} )); then
    echo "[FAIL] ${#missing[@]} package(s) are not published in any configured repository:"
    printf '  - %s\n' "${missing[@]}"
    echo "mkarchiso would abort with 'target not found'. Provide a repository that"
    echo "publishes them, or remove them from the list."
    exit 1
fi

echo "[PASS] Every listed package resolves against the configured repositories."
