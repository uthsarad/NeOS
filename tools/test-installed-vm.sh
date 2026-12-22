#!/bin/bash
# Interactive Calamares and login, automated assertions. Never attach host disks.
set -euo pipefail
iso=${1:?usage: bash tools/test-installed-vm.sh path/to/neos.iso [--offline]}
network='user,model=virtio-net-pci'
case ${2:-} in
    --offline) network=none ;;
    '') ;;
    *) echo 'Unknown option; use --offline to disconnect the VM' >&2; exit 2 ;;
esac
[[ -f $iso && $iso != *,* ]] || { echo 'Expected a regular ISO path without commas' >&2; exit 1; }
for tool in qemu-img qemu-system-x86_64 xorriso timeout; do command -v "$tool" >/dev/null; done
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
qemu-img create -f qcow2 "$work/test.qcow2" 48G
vm=(qemu-system-x86_64 -m 6144 -smp 4 -machine accel=kvm:tcg -no-reboot -nic "$network"
    -drive "file=$work/test.qcow2,if=none,id=test,format=qcow2"
    -device "virtio-blk-pci,drive=test,serial=NeOS-QA-disposable")
echo 'Install with Calamares: Erase Disk, Btrfs, no encryption. Restart when done.'
timeout 2h "${vm[@]}" -boot d -cdrom "$iso"

# No installer media on either subsequent boot. The read-only test CD has
# no boot loader and the probe checks the VM disk serial before any writes.
xorriso -as mkisofs -V NEOS_QA -o "$work/check.iso" -R -graft-points \
    "check.sh=$(dirname "$0")/installed-guest-check.sh"
for stage in first restored; do
    echo "Disk boot ($stage): log in and run in a terminal:"
    echo 'sudo mount -o ro /dev/sr0 /mnt && sudo bash /mnt/check.sh'
    echo 'The test restarts this disposable VM after checking the desktop.'
    timeout 25m "${vm[@]}" -boot c -cdrom "$work/check.iso" -serial "file:$work/$stage.log"
    grep -q "NEOS-QA-PASS $stage" "$work/$stage.log" || { echo "Failed: $stage" >&2; exit 1; }
done
echo '[PASS] Installed desktop and restored snapshot booted without installer media.'
