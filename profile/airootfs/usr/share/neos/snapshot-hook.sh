#!/bin/bash
# Manual package transactions remain possible during recovery; never hide a
# missing snapshot. The updater handles its own pair and blocks on pre failure.
set -eu
[[ -z ${NEOS_AUTOUPDATE_ACTIVE:-} ]] || exit 0
state=/run/neos-pacman-pre-snap.id
warn() {
    echo "NeOS snapshot warning: $*" >&2
    logger -t neos-snapshot -- "$*" || true
    exit 0
}
case ${1:-} in
    pre)
        umask 077
        rm -f -- "$state" || warn 'Could not reset snapshot state'
        [[ $(stat -f -c %T /) == btrfs ]] || warn 'No snapshot: root is not Btrfs'
        id=$(snapper --config=root create --type pre --print-number --cleanup-algorithm number \
            --description 'Pre-package operation') || warn 'Pre-snapshot failed; continuing without rollback protection'
        [[ $id =~ ^[1-9][0-9]*$ ]] || warn 'No valid pre-snapshot number returned'
        printf '%s\n' "$id" > "$state" || warn "Cannot record pre-snapshot $id"
        ;;
    post)
        [[ -f $state && ! -L $state ]] || exit 0
        id=$(<"$state")
        rm -f -- "$state"
        [[ $id =~ ^[1-9][0-9]*$ ]] || warn 'Invalid pre-snapshot number'
        snapper --config=root create --type post --pre-number "$id" --cleanup-algorithm number \
            --description 'Post-package operation' || warn "Post-snapshot failed; pre-snapshot: $id"
        ;;
    *) exit 2 ;;
esac
