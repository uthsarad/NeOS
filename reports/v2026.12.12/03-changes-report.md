# Live Installer Boot Rework

## Changes

- Explicitly set `systemd.unit=graphical.target` in every GRUB, Syslinux, and PXE live boot entry. The rootfs already selected the graphical default, but the boot entries did not enforce it.
- Clarify in the live welcome window that users can try NeOS without installing and that Calamares presents the partition plan for confirmation before writing to disk.
- Extend the live-boot regression gate to cover each boot entry, the automatic Try/Install welcome actions, and Calamares confirmation settings.
- Document the graphical live-boot contract and synchronize `VERSION`, `os-release`, tool version constants, and the changelog.

The current source already uses the NeOS logo splash and contains no cat-era loader assets; the existing boot/splash regression test confirms this.

## Validation

Static boot, welcome, release-stamp, documentation, Go, Ruby, and .NET checks passed. UI rendering and live-ISO boot could not be verified because PyQt6/QtQuick, QEMU, and `mkarchiso` are unavailable in this environment.
