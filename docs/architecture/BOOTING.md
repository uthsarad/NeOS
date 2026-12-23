# Booting Process in NeOS

[← Back to Documentation Index](../README.md#documentation)

The starting code for the booting process in NeOS is primarily located within
`profile/grub/` and `profile/syslinux/`, configured via `profile/profiledef.sh`.

The live kernel is **`linux-lts`** (`vmlinuz-linux-lts` /
`initramfs-linux-lts.img`). Older revisions of this page named `vmlinuz-linux`,
which this profile does not ship.

## UEFI Booting (GRUB)

The UEFI boot process is handled by GRUB. The configuration file is:

*   **`profile/grub/grub.cfg`**: menu entries for booting NeOS in UEFI mode.
    The menu is shown for 3 seconds (`timeout=3`, `timeout_style=menu`) so
    Copy-to-RAM / Safe Graphics / Verbose are reachable without holding a key.
    ESC/SHIFT still interrupt.

Entries (BIOS and UEFI share the same set):

| Entry | What it does |
| :--- | :--- |
| **Try or Install NeOS (Live Desktop)** | Default. Quiet splash, overlay on the boot media (`copytoram=n`). Opens the live desktop and Try / Install welcome window. |
| **NeOS (Copy to RAM)** | `copytoram=y` — the live image is copied into RAM and the USB stick can be removed. Needs enough RAM for the squashfs plus a 4G overlay. |
| **NeOS (Safe Graphics)** | `nomodeset`. Use when the desktop does not appear. |
| **NeOS (Verbose)** | No `quiet`/`splash`, `loglevel=7`. Use with `neos-doctor` when a boot hangs. |
| **NeOS (Screen Reader)** | `accessibility=on` starts the live screen-reader stack (`neos-accessibility.service`). |
| **UEFI Firmware Settings** | UEFI only: reboots into the firmware setup (`fwsetup`). |
| **Reboot** / **Power Off** | Leave the boot menu without booting. (BIOS also offers **Boot existing OS**.) |

Every live entry passes `console=tty0 console=ttyS0,115200` so CI's QEMU smoke
test can read the `NEOS-BOOT-OK` marker from `neos-boot-probe.service`. The probe
runs as a background service, not a oneshot job in `graphical.target`: a failed
desktop must not hold the target (and the boot splash) open for the probe
timeout. When it does fail, it writes the recovery steps to tty1 as well as the
serial console.

## BIOS Booting (Syslinux)

The BIOS boot process is handled by Syslinux in `profile/syslinux/`:

*   **`syslinux.cfg`**: dispatches PXE vs local boot.
*   **`archiso_sys.cfg`**: the same menu entries as GRUB, including Copy-to-RAM.
*   **`archiso_pxe.cfg`**: PXE.
*   **`archiso_head.cfg`**: 3 second timeout (`TIMEOUT 30`, units of 1/10 s).

## After the kernel

1. `mkinitcpio` hooks (`archiso`, `archiso_loop_mnt`, Plymouth) find the ISO
   (`archisolabel=NEOS_ISO`) and pivot onto the squashfs.
2. Every live boot entry explicitly selects `systemd.unit=graphical.target`,
   and the root filesystem keeps `graphical.target` as its default. Before
   SDDM starts, `neos-session-select` picks the display session: Plasma on
   Wayland on Intel, AMD and NVIDIA (proprietary) graphics, Xfce on X11
   (`xfce`) in VMs, with `nomodeset` (Safe Graphics) and on other drivers.
   SDDM then autologs in `liveuser` to that session.
   `neos.session=wayland|x11` on the kernel command line overrides the choice.
   If SDDM cannot produce either a greeter or a graphical `liveuser` session
   within 45 seconds, `neos-live-fallback.service` stops it and starts Xfce on
   X11 directly on tty7, so the live medium still offers Try / Install instead
   of dropping to a tty1 login prompt. The fallback is live-only.
3. If a volume labelled `cidata` / `NEOSCIDATA` is present,
   `neos-autoinstall` may auto-launch Calamares with identity pre-filled
   (partitioning is still confirmed) — see
   [Assisted install](../user-guide/AUTOINSTALL.md).
4. Otherwise the welcome app offers Try / Install.

`neos-doctor` (and `neos-doctor --json`) reports whether `graphical.target`
and SDDM actually came up — the same evidence the ISO smoke test asserts.

## Profile Definition

*   **`profile/profiledef.sh`**: `bootmodes` lists GRUB (UEFI, including ia32)
    and Syslinux (BIOS). `iso_label="NEOS_ISO"` is what the bootloaders search
    for.

## Medieval boot menu

The UEFI ISO and installed system share the `neos-medieval` graphical GRUB
theme: dark stone, brass borders, parchment text and castle silhouettes. The
BIOS Syslinux menu uses matching artwork. The default entry still boots the
live desktop automatically. Firmware without a supported graphical mode can
use the text menu.

Theme assets and fonts are committed, so ISO builds do not require Pillow.
To change the artwork, edit `tools/gen-grub-theme.py` and the ISO theme's
`theme.txt`, then run `python3 tools/gen-grub-theme.py` and
`bash tools/gen-manifests.sh`. Run `bash tests/verify_grub_theme.sh` to verify
that ISO and installed assets match and are included in installation.
