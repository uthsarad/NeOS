<p align="center">
  <img src="docs/assets/neos-logo.png" alt="NeOS logo" width="128" height="128">
</p>

<h1 align="center">NeOS</h1>

<p align="center"><strong>Arch power, without the chaos.</strong><br>
A curated, snapshot-based desktop distribution built on Arch Linux, with KDE Plasma 6,
rollback-protected updates and a desktop that feels familiar from day one.</p>

<p align="center">
  <a href="https://github.com/uthsarad/NeOS/actions/workflows/build-iso.yml"><img src="https://github.com/uthsarad/NeOS/actions/workflows/build-iso.yml/badge.svg?branch=testing" alt="ISO build status"></a>
  <a href="https://github.com/uthsarad/NeOS/releases"><img src="https://img.shields.io/github/v/release/uthsarad/NeOS?include_prereleases&style=flat-square&color=38bdf8&label=release" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/status-beta-38bdf8?style=flat-square" alt="Status: beta">
  <img src="https://img.shields.io/badge/arch-x86__64-informational?style=flat-square" alt="Architecture: x86_64">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-green?style=flat-square" alt="License: MIT"></a>
</p>

<p align="center">
  <a href="https://neosweb.netlify.app">Website</a> ·
  <a href="https://github.com/uthsarad/NeOS/releases">Download</a> ·
  <a href="docs/user-guide/HANDBOOK.md">Handbook</a> ·
  <a href="docs/user-guide/TROUBLESHOOTING.md">Troubleshooting</a> ·
  <a href="https://github.com/uthsarad/NeOS/issues">Report a problem</a>
</p>

> **NeOS is in beta.** Every 2026 build is a pre-release for testing. Try it in a
> virtual machine or on a spare disk first, and keep backups of anything you care about.

---

## What NeOS is

Arch Linux is fast, current and flexible, but it expects you to assemble and maintain
the system yourself. NeOS keeps plain Arch underneath and adds the parts Arch
deliberately leaves out:

- **A finished KDE Plasma 6 desktop.** Start menu, taskbar and system tray where
  someone coming from Windows expects them, with Firefox, LibreOffice, VLC, Discover
  and Flatpak ready to use. Plasma runs on Wayland on Intel, AMD and NVIDIA
  graphics; virtual machines, Safe Graphics and other display drivers fall back to
  Xfce on X11 automatically
  ([choosing a session](docs/user-guide/TROUBLESHOOTING.md#choosing-wayland-or-x11)).
- **Updates you can undo.** The root filesystem is Btrfs. Automatic updates require a
  pre-update snapshot. Manual package operations request snapshots too, but can
  continue with a warning if Snapper fails. Boot a known-good snapshot from the
  GRUB menu to recover a system that no longer reaches the desktop.
- **Hands-off maintenance.** `neos-autoupdate` checks for updates every day, refuses
  to run without snapshot protection or enough free disk space, and tells you on the
  desktop when an update succeeded or failed.
- **Hardware that works on first boot.** Firmware, the open NVIDIA driver (installed
  systems), Intel thermal management, printing, scanning, Bluetooth and mobile
  broadband are included. Inside a VM without 3D acceleration, the desktop falls back
  to software rendering instead of a black screen.
- **Secure defaults.** UFW firewall enabled, hardened kernel parameters, a tightened
  SSH configuration (no root login) and sandboxed NeOS services. Secure Boot signing
  tools (`sbctl`, `mokutil`) are included for users who want to enroll their own keys.
- **Wireless sharing, AirPlay & iPhone Mirroring (ZeroAir, Shairport Sync & iPhone Mirror).**
  [ZeroAir](https://github.com/NimuthuGanegoda/ZeroAir) has been merged into NeOS
  for AirDrop / Android Quick Share file transfers (`neos-zeroair`), alongside
  [Shairport Sync](https://github.com/mikebrady/shairport-sync) (`neos-shairport`)
  for AirPlay 2 wireless audio over PipeWire and
  [iPhone Mirror](https://github.com/0xCodez/iphone-mirror-windows) (`neos-iphone-mirror`)
  for wireless AirPlay screen mirroring with sound and optional USB control
  ([Apple & cross-device interop](docs/architecture/APPLE_INTEROP.md),
  [ZeroAir integration](docs/architecture/ZEROAIR_INTEGRATION.md)).
- **NekoDrop upstream tracking only.** NeOS tracks a pinned commit of
  [NekoDrop](https://github.com/zheznanohana/nekodrop) for upstream visibility, but
  it remains Windows-only: NeOS has no maintained Linux/WSL runtime path, so the
  project is not vendored or included in the ISO.
- **Still your computer.** No account and no telemetry: crash reports are sent only
  if you opt in and confirm each one. Everything is standard Arch packages and
  configuration, so you can change anything.

It runs well on the many 64-bit machines that Windows 11 no longer supports: 4 GB of
RAM is the floor and 8 GB is comfortable.

## Screenshots

| Welcome (live session) | Login screen |
| :---: | :---: |
| ![NeOS welcome window with Try NeOS and Install NeOS buttons](docs/assets/neos-welcome.png) | ![NeOS login screen](docs/assets/neos-sddm-login.png) |

| Installer | Default wallpaper |
| :---: | :---: |
| ![NeOS installer slideshow](docs/assets/neos-calamares-installer.png) | ![NeOS wallpaper](docs/assets/neos-desktop-wallpaper.png) |

<sub>Rendered from the current sources by the tools in [`tools/`](tools/) (see
[Visual identity](docs/architecture/BRAND_STRUCTURE.md#visual-identity)).</sub>

## Install

**Requirements:** a 64-bit (x86_64) PC, 4 GB RAM (8 GB recommended), 20 GB of free
disk (SSD recommended; snapshots need room) and a USB stick of 8 GB or more.

1. **Download** the latest ISO from [Releases](https://github.com/uthsarad/NeOS/releases)
   (direct download or BitTorrent). Each release also carries `SHA256SUMS`,
   `SHA512SUMS` and VirtualBox/VMware appliance templates.
2. **Verify** the download: `sha256sum -c SHA256SUMS --ignore-missing`.
3. **Write** the ISO to a USB stick with Ventoy, Rufus or balenaEtcher. In a VM,
   attach the ISO instead ([VM guide](docs/user-guide/VM_STARTUP.md)).
4. **Boot** the stick with Secure Boot disabled. You land in a live KDE Plasma
   desktop; try it, then choose **Install NeOS**.
5. **Install** with the Calamares wizard: location, keyboard, disk and user, then
   reboot. A typical install takes 20 to 30 minutes.

The published ISOs install their packages from the network, so keep the machine
online during installation. An ISO you build yourself with `sudo ./build.sh` embeds an
offline package repository and installs without a connection. Calamares checks
package resolution and required NeOS files before partitioning. Use Btrfs for
the root and keep `/boot` inside it (the EFI partition goes at `/boot/efi`).

The boot menu also offers **Copy to RAM**, **Safe Graphics** (for GPUs that show a
black screen) and **Screen Reader**, which starts with speech on: espeakup on the
text consoles and the Orca screen reader on the desktop and in the installer. A
system installed from that entry keeps the screen reader on.
Unattended installs are covered in [Assisted install](docs/user-guide/AUTOINSTALL.md).

## After installing

| Tool | What it does |
| :--- | :--- |
| **NeOS Operations Hub** | Menu entry for system updates, snapshot browsing and rollback, crash-reporting settings and bug reports. |
| `neos-autoupdate` | Daily snapshot-protected system update (`neos-autoupdate.timer`). |
| `snapper -c root list` | Lists the rollback points; see [Troubleshooting](docs/user-guide/TROUBLESHOOTING.md) for restoring one. |
| `neos-doctor` | Health report: graphical target, login manager, network, failed services, memory and disk. Attach its output (`--json`) to bug reports. |
| `neos-driver-manager` | Detects GPU, network and CPU hardware and reports the driver in use or the package to install. |
| `neos-display-sync` | On X11 sessions, keeps touchscreen and tablet input aligned with screen rotation and applies display scaling. (On Wayland, KWin does this itself.) |
| `neos-zeroair` | Wireless file sharing with Apple AirDrop and compatible Android Quick Share devices, merged from [ZeroAir](https://github.com/NimuthuGanegoda/ZeroAir) (also available as an opt-in `neos-zeroair.service` daemon). |
| `neos-shairport` | AirPlay 2 wireless audio receiver powered by [Shairport Sync](https://github.com/mikebrady/shairport-sync), [NQPTP](https://github.com/mikebrady/nqptp), and [Avahi](https://github.com/avahi/avahi) over PipeWire (`/etc/neos/shairport-sync.conf`). |
| `neos-iphone-mirror` | Wireless AirPlay iPhone screen-mirroring receiver in a floating window with sound and optional USB WebDriverAgent control, integrated from [0xCodez/iphone-mirror-windows](https://github.com/0xCodez/iphone-mirror-windows) with community GitHub fixes and NeOS Linux/PipeWire support. |

### Apple Support — ZeroAir Merger, Shairport Sync & iPhone Mirror

- **ZeroAir Merger:** **[ZeroAir](https://github.com/NimuthuGanegoda/ZeroAir)** has been
  merged into NeOS. The full protocol layer (built on
  [seemoo-lab/opendrop](https://github.com/seemoo-lab/opendrop)), background service,
  and C AWDL/OWL core driver (built on [seemoo-lab/owl](https://github.com/seemoo-lab/owl))
  live in [`tools/zeroair/`](tools/zeroair/), with the hardened Python runtime shipped
  in `/usr/share/neos/zeroair/` via `neos-zeroair` and the opt-in `neos-zeroair.service`
  ([ZeroAir integration](docs/architecture/ZEROAIR_INTEGRATION.md)).
- **Shairport Sync (AirPlay 2 Audio):** Installed via Arch `extra` packages
  `shairport-sync`, `avahi`, `nss-mdns`, and `nqptp` ([mikebrady/shairport-sync](https://github.com/mikebrady/shairport-sync),
  [mikebrady/nqptp](https://github.com/mikebrady/nqptp),
  [avahi/avahi](https://github.com/avahi/avahi)), preconfigured for PipeWire in
  `/etc/neos/shairport-sync.conf` and managed via `neos-shairport`.
- **iPhone Mirror (AirPlay Screen Mirroring):** Integrated from
  [0xCodez/iphone-mirror-windows](https://github.com/0xCodez/iphone-mirror-windows)
  (incorporating PlayFair and crediting
  [openairplay/airplay2-receiver](https://github.com/openairplay/airplay2-receiver),
  [omarroth/doubletake](https://github.com/omarroth/doubletake), and
  [appium/WebDriverAgent](https://github.com/appium/WebDriverAgent)) into
  [`tools/iphone-mirror/`](tools/iphone-mirror/) and `/usr/share/neos/iphone-mirror/`
  (`neos-iphone-mirror`), with upstream GitHub fixes applied:
  - [`0xCodez/iphone-mirror-windows#5`](https://github.com/0xCodez/iphone-mirror-windows/pull/5)
    (`neomafo88@974b0aa`, `d88b5e8`, fixing [`#2`](https://github.com/0xCodez/iphone-mirror-windows/issues/2)):
    Python 3.14+/3.15 `asyncio.run_in_executor` startup crash fix and `.dSYM` bundle
    stripping from WebDriverAgent `.ipa` packages.
  - [`0xCodez/iphone-mirror-windows#3`](https://github.com/0xCodez/iphone-mirror-windows/pull/3)
    (`botnick:debug-logging`): `--debug` flag, redacted AirPlay `SETUP` plist logging,
    and NTP timing reply logging.
  - [`kshyapk66-collab/iphone-mirror-windows@b24066f`](https://github.com/kshyapk66-collab/iphone-mirror-windows/commit/b24066f):
    increased audio jitter buffer headroom to eliminate Wi-Fi dropouts.
  - [`Magnus-Krill/iPhone-mirror` `PORTING.md`](https://github.com/Magnus-Krill/iPhone-mirror/blob/main/linux/PORTING.md)
    / [`FDH2/UxPlay#535`](https://github.com/FDH2/UxPlay/issues/535) /
    [`#540`](https://github.com/FDH2/UxPlay/issues/540): iOS 27 empty/truncated codec
    config packet guards and typeless `TEARDOWN` handling.
  - NeOS Linux adaptations: native PipeWire (`pw-play`) / PulseAudio (`pacat`) audio
    fallback, XDG config paths, `QDesktopServices` log opening, and win32-scoped
    virtual-key shortcuts.
- **Multi-feature upstream tracking:** [`tools/upstreams.json`](tools/upstreams.json)
  and [`tools/neos-upstreams.sh`](tools/neos-upstreams.sh) track pinned commit SHAs,
  licenses, and applied patches for ZeroAir, iPhone Mirror, and Shairport Sync, plus
  the fetch-only Windows NekoDrop project, using `upstream-*` remotes
  (`pushurl = DISABLED`). NekoDrop is tracking-only, not shipped.
  See [Apple & cross-device interoperability](docs/architecture/APPLE_INTEROP.md) for
  full details, references, and firewall rules.

## Documentation

- [Documentation index](docs/README.md): everything in `docs/`
- [Handbook](docs/user-guide/HANDBOOK.md): installation and first setup
- [Running NeOS in a VM](docs/user-guide/VM_STARTUP.md)
- [Troubleshooting](docs/user-guide/TROUBLESHOOTING.md): recovery, rollback and common problems
- [Architecture](docs/architecture/ARCHITECTURE.md) and [Roadmap](docs/architecture/ROADMAP.md)

## Building the ISO

NeOS is an [archiso](https://wiki.archlinux.org/title/Archiso) profile. On an Arch
system with `archiso` installed, run from the repository root:

```bash
sudo ./build.sh                     # full build, including the offline install repo
sudo ./build.sh --no-offline-repo   # smaller and faster; installs from the network
sudo ./build.sh --ci                # non-interactive (never prompts about a stale work/)
```

`build.sh` is the only build entrypoint. CI runs the same script with
`--ci --no-offline-repo`, so a local build follows the same code path as a published
release. Run `./build.sh --help` for all options.

## How releases are tested

Every push to `testing` builds an ISO in GitHub Actions and runs:

- ShellCheck and a Trivy vulnerability scan;
- the `tests/verify_*.sh` gates (package lists, installer configuration, services,
  branding, security settings and more) with every toolchain installed, so no gate is
  silently skipped;
- a boot test of the finished ISO in QEMU under both BIOS and UEFI, which fails unless
  the live desktop actually starts and draws a non-blank screen.

The CI interaction test stops at the installer welcome page. For a complete
installation, first boot and rollback check, follow the [interactive VM test](docs/development/QUICKSTART.md#build-and-installed-system-test).

Run `python tools/audit.py` from Windows (WSL required), or
`python3 tools/audit.py --snapshot` on Linux, for a repeatable audit with
per-check logs and a JSON summary in `reports/audit-latest/`. Add
`--strict --include-ui` for full tool validation and UI rendering. ISO boot
checks run separately through `build.sh`. See [Contributing](CONTRIBUTING.md#reproducible-audits)
for dependencies and targeted checks.

## Project layout

| Path | Contents |
| :--- | :--- |
| [`profile/`](profile/) | The archiso profile: package list, boot menus and the `airootfs/` overlay (installer, branding, NeOS tools). |
| [`build.sh`](build.sh) | Single build entrypoint for local and CI builds. |
| [`tests/`](tests/) | Repository gates (`verify_*.sh`); run all of them before opening a pull request. |
| [`tools/`](tools/) | Manifest generation, brand-asset rendering, merged [ZeroAir](tools/zeroair/) (`protocol_layer/` and `core_driver/`), integrated [iPhone Mirror](tools/iphone-mirror/), and helper tools: a profile auditor (Rust), mirror benchmark CLI (Go), security inspector (.NET) and task runner (Ruby). |
| [`docs/`](docs/) | User guides, architecture notes and decision records. |

## Built on

NeOS is assembled from the work of these projects:
[Arch Linux](https://archlinux.org) ·
[KDE Plasma](https://kde.org/plasma-desktop/) ·
[Calamares](https://calamares.io) (built by [Garuda Linux](https://garudalinux.org)) ·
[Snapper](http://snapper.io) ·
[grub-btrfs](https://github.com/Antynea/grub-btrfs) ·
[Chaotic-AUR](https://aur.chaotic.cx) ·
[ZeroAir](https://github.com/NimuthuGanegoda/ZeroAir) (merged; built on [OpenDrop](https://github.com/seemoo-lab/opendrop) & [OWL](https://github.com/seemoo-lab/owl)) ·
[Shairport Sync](https://github.com/mikebrady/shairport-sync) ([NQPTP](https://github.com/mikebrady/nqptp), [Avahi](https://github.com/avahi/avahi)) ·
[iPhone Mirror](https://github.com/0xCodez/iphone-mirror-windows) ([PlayFair](tools/iphone-mirror/licenses/playfair-LICENSE.md), [WebDriverAgent](https://github.com/appium/WebDriverAgent))

## Contributing

Bug reports and pull requests are welcome. Please read the
[contribution guidelines](CONTRIBUTING.md) and the [code of conduct](CODE_OF_CONDUCT.md)
first, and report security issues privately as described in [SECURITY.md](SECURITY.md).

NeOS is created by [Uthsara](https://github.com/uthsarad) with
[Nimuthu Ganegoda](https://github.com/NimuthuGanegoda) and
[contributors](https://github.com/uthsarad/NeOS/graphs/contributors).

## License

[MIT](LICENSE). The merged ZeroAir / OpenDrop / OWL components under
[`tools/zeroair/`](tools/zeroair/) and `/usr/share/neos/zeroair/`, and the integrated
iPhone Mirror / PlayFair components under [`tools/iphone-mirror/`](tools/iphone-mirror/)
and `/usr/share/neos/iphone-mirror/`, remain under GPL-3.0
([ZeroAir LICENSE](tools/zeroair/LICENSE),
[iPhone Mirror LICENSE](tools/iphone-mirror/LICENSE),
[PlayFair LICENSE](tools/iphone-mirror/licenses/playfair-LICENSE.md)). Bundled packages
(including Shairport Sync, NQPTP, and Avahi) remain under their own upstream licenses.
