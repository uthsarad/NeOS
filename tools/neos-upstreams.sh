#!/usr/bin/env bash
# neos-upstreams.sh — Manage multiple fetch-only feature upstream remotes for NeOS.
# Reads tools/upstreams.json so every clone can inspect, configure, and check
# feature upstreams (ZeroAir, iPhone Mirror, Shairport Sync, etc.) safely.
set -euo pipefail

export PATH="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MANIFEST="${NEOS_UPSTREAMS_MANIFEST:-${REPO_ROOT}/tools/upstreams.json}"

usage() {
    cat <<'EOF'
Usage: tools/neos-upstreams.sh <command>

Manage multiple feature upstream remotes defined in tools/upstreams.json.

Commands:
  list             List all tracked feature upstreams and pinned commits
  setup-remotes    Add/update fetch-only upstream-* remotes (pushurl=DISABLED)
  check            Compare pinned commits against live remote HEADs
  fetch            Configure remotes and fetch all feature upstream branches
  -h, --help       Show this help message
EOF
}

if [[ ! -f "${MANIFEST}" ]]; then
    printf 'neos-upstreams: manifest not found: %s\n' "${MANIFEST}" >&2
    exit 1
fi

read_entries() {
    python3 - "${MANIFEST}" <<'PY'
import json, sys
data = json.load(open(sys.argv[1], encoding="utf-8"))
for item in data.get("upstreams", []):
    print("\t".join([
        item["name"],
        item["remote"],
        item["repo"],
        item["url"],
        item["branch"],
        item["pinned_commit"],
        item["mode"],
    ]))
PY
}

cmd_list() {
    printf '%-16s %-24s %-34s %-10s %s\n' "FEATURE" "REMOTE" "REPOSITORY" "BRANCH" "PINNED"
    while IFS=$'\t' read -r name remote repo _url branch pinned _mode; do
        printf '%-16s %-24s %-34s %-10s %s\n' "${name}" "${remote}" "${repo}" "${branch}" "${pinned:0:12}"
    done < <(read_entries)
}

cmd_setup_remotes() {
    while IFS=$'\t' read -r _name remote _repo url branch _pinned _mode; do
        if git -C "${REPO_ROOT}" remote get-url "${remote}" >/dev/null 2>&1; then
            git -C "${REPO_ROOT}" remote set-url "${remote}" "${url}"
        else
            git -C "${REPO_ROOT}" remote add -t "${branch}" "${remote}" "${url}"
        fi
        git -C "${REPO_ROOT}" remote set-url --push "${remote}" DISABLED
        printf '[OK] configured fetch-only remote %-24s -> %s (push=DISABLED)\n' "${remote}" "${url}"
    done < <(read_entries)
}

cmd_check() {
    local behind=0
    while IFS=$'\t' read -r name _remote repo url branch pinned _mode; do
        local remote_sha
        remote_sha="$(git ls-remote "${url}" "refs/heads/${branch}" | awk '{print $1}' | head -n 1)"
        if [[ -z "${remote_sha}" ]]; then
            printf '[WARN] %-16s (%s@%s): unable to query remote\n' "${name}" "${repo}" "${branch}"
            continue
        fi
        if [[ "${remote_sha}" == "${pinned}" ]]; then
            printf '[UP-TO-DATE] %-16s %s@%s (%s)\n' "${name}" "${repo}" "${branch}" "${pinned:0:12}"
        else
            printf '[UPDATE]     %-16s %s@%s pinned=%s remote=%s\n' \
                "${name}" "${repo}" "${branch}" "${pinned:0:12}" "${remote_sha:0:12}"
            behind=$((behind + 1))
        fi
    done < <(read_entries)
    if (( behind > 0 )); then
        printf '%d upstream(s) have newer commits available.\n' "${behind}"
    else
        printf 'All tracked feature upstreams are up to date.\n'
    fi
}

cmd_fetch() {
    cmd_setup_remotes
    while IFS=$'\t' read -r _name remote _repo _url branch _pinned _mode; do
        printf 'Fetching %s (%s)...\n' "${remote}" "${branch}"
        git -C "${REPO_ROOT}" fetch --no-tags "${remote}" "${branch}"
    done < <(read_entries)
}

cmd="${1:-}"
case "${cmd}" in
    -h|--help|help|"")
        usage
        ;;
    list)
        cmd_list
        ;;
    setup-remotes)
        cmd_setup_remotes
        ;;
    check)
        cmd_check
        ;;
    fetch)
        cmd_fetch
        ;;
    *)
        printf 'neos-upstreams: unknown command: %s\n' "${cmd}" >&2
        usage >&2
        exit 2
        ;;
esac
