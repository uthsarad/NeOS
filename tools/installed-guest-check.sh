#!/bin/bash
# Only for the temporary virtual disk created by test-installed-vm.sh.
set -euo pipefail
[[ $(cat /sys/block/vda/serial) == NeOS-QA-disposable && ! -d /run/archiso ]]
[[ $(findmnt -nvo SOURCE /) =~ ^/dev/vda[0-9]+$ ]]
[[ $(findmnt -no FSROOT /) == /@ && $(findmnt -no FSTYPE /) == btrfs ]]
for path in /home /var/cache /var/log /.snapshots; do mountpoint -q "$path"; done
systemctl is-active --quiet sddm
systemctl is-active --quiet NetworkManager
systemctl is-enabled --quiet neos-autoupdate.timer
pgrep -u "${SUDO_UID:?run via sudo from the installed desktop}" -x 'xfce4-session|plasmashell' >/dev/null
snapper --config=root list
# /var/log survives rollback; /etc must revert. Checking the subvolume ID
# also catches booting the unchanged root despite a successful command.
state=/var/log/neos-qa-root
marker=/etc/neos-qa-state
current=$(btrfs inspect-internal rootid /)
if [[ -s $state ]]; then
    [[ $(cat "$state") != "$current" && $(cat "$marker") == before ]]
    echo 'NEOS-QA-PASS restored' > /dev/ttyS0
else
    echo before > "$marker"
    id=$(snapper --config=root create --print-number --description 'NeOS VM test')
    echo after > "$marker"
    neos-rollback "$id"
    echo "$current" > "$state"
    echo 'NEOS-QA-PASS first' > /dev/ttyS0
fi
systemctl reboot
