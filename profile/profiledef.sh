#!/usr/bin/env bash
# NeOS installation media profile definition
# shellcheck disable=SC2034

iso_name="neos"
iso_label="NEOS_ISO"
iso_publisher="NeOS Team <https://github.com/uthsarad/NeOS>"
iso_application="NeOS Installation Media"
iso_version="$(date +%Y.%m.%d)"
install_dir="neos"
buildmodes=('iso')
bootmodes=('bios.syslinux.mbr' 'bios.syslinux.eltorito' 'uefi-ia32.grub.esp' 'uefi-x64.grub.esp' 'uefi-x64.grub.eltorito')
arch="x86_64"
pacman_testing="false"

pacman_conf="pacman.conf"
airootfs_image_type="squashfs"
# zstd instead of xz: xz has the slowest decompression of any squashfs codec, so
# every binary launch in the live session paid a CPU cost — painful in a VM on
# software rendering. zstd decompresses several times faster (snappier live
# desktop) at the same speed regardless of level, so we use the max level (22)
# to keep the image as small as possible (there is no ISO size gate; releases go to
# SourceForge, which has no per-asset limit).
airootfs_image_tool_options=('-comp' 'zstd' '-Xcompression-level' '22' '-b' '1M')

file_permissions=(
  ["/usr/local/bin/neos-boot-probe"]="0:0:755"
  ["/usr/local/bin/neos-live-fallback"]="0:0:755"
  ["/root"]="0:0:750"
  ["/root/customize_airootfs.sh"]="0:0:755"
  ["/etc/sudoers.d"]="0:0:750"
  ["/etc/sudoers.d/wheel"]="0:0:440"
  ["/etc/issue"]="0:0:644"
  ["/etc/polkit-1/rules.d"]="0:102:750"
  ["/etc/snapper/configs"]="0:0:750"
  ["/etc/snapper/configs/root"]="0:0:640"
  ["/usr/local/bin/neos-driver-manager"]="0:0:755"
  ["/usr/local/bin/neos-autoupdate.sh"]="0:0:755"
  ["/usr/local/bin/neos-liveuser-setup"]="0:0:755"
  ["/usr/local/bin/chcon"]="0:0:755"
  ["/usr/local/bin/neos-pacstrap"]="0:0:755"
  ["/usr/local/bin/neos-welcome"]="0:0:755"
  ["/usr/local/bin/neos-welcome-app"]="0:0:755"
  ["/usr/local/bin/neos-desktop-setup"]="0:0:755"
  ["/usr/local/bin/neos-vm-graphics"]="0:0:755"
  ["/usr/local/bin/neos-accessibility"]="0:0:755"
  ["/usr/local/bin/neos-secureboot-setup"]="0:0:755"
  ["/usr/local/bin/neos-operations-hub"]="0:0:755"
  ["/usr/local/bin/neos-hardware-setup"]="0:0:755"
  ["/usr/local/bin/neos-display-sync"]="0:0:755"
  ["/usr/local/bin/neos-autoinstall"]="0:0:755"
  ["/usr/local/bin/neos-doctor"]="0:0:755"
  ["/usr/local/bin/neos-rollback"]="0:0:755"
  ["/usr/local/bin/neos-session-select"]="0:0:755"
  ["/usr/local/bin/neos-polkit-agent"]="0:0:755"
  ["/usr/local/bin/neos-zeroair"]="0:0:755"
  ["/usr/local/bin/neos-shairport"]="0:0:755"
  ["/usr/local/bin/neos-iphone-mirror"]="0:0:755"
  ["/usr/lib/calamares/modules/neospacstrap/main.py"]="0:0:755"
)
