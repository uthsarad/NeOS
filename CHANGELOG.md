# Changelog

All notable changes to this project will be documented in this file.

## [Unreleased]

### Fixed
- ISO builds no longer abort inside `mkarchiso` with `target not found`: `tools/check-package-sources.sh` resolves the whole live package list against the configured repositories before the bootstrap starts, and `xf86-video-vmware` is gone from `packages.x86_64` — the Arch repositories dropped it and chaotic-aur never carried it, so every build failed regardless of the guest type. VMware guests use the in-kernel `vmwgfx`/`modesetting` path. The dependency errors now print one command with the official packages the build needs (`archiso`, `squashfs-tools`, `zstd`, `libisoburn`, `libarchive`, `pacman-contrib`, `python`).
- The bundled ZeroAir AirDrop stack pins `minimum_version = TLS 1.2` on both TLS contexts instead of relying on the library default floor, and the OpenDrop server logs request header names (and paths without their query strings) rather than raw header values, clearing the "insecure SSL/TLS version" and "clear-text logging of sensitive information" findings.
- The offline install-repo embed step no longer aborts every local `sudo ./build.sh`: `xorriso` only accepts `0` or `32-63` as the `-return_with` exit value, so `-return_with SORRY 1` was rejected before the staged ISO was opened and the build died at the last step (CI stayed green because it builds with `--no-offline-repo`). The offline path also checks for `python3` up front — `tools/gen-install-repo.sh` extracts detached package signatures with it and `archiso` does not install it — instead of failing after the full package download.
- The live medium now falls back to Xfce on X11 (tty7) if SDDM does not produce a greeter or a `liveuser` session within 45 seconds, and SDDM no longer hard-requires the runtime `liveuser` setup service or exits to tty1 after a crashed autologin session. The fallback is live-only and ships `xorg-xinit`/`xorg-xauth`.
- The live boot probe no longer holds `graphical.target` (and `plymouth-quit-wait`) open while it waits for the desktop, so a failed graphical start shows the console diagnostic instead of leaving the boot splash frozen for the full probe timeout.
- The installed-system overlay now always carries the `display-manager.service` alias, so `graphical.target` still starts SDDM if Calamares' service-enablement step is skipped.
- SDDM now retries a late virtual-machine display seat (five attempts, 2s apart) instead of exhausting upstream's two-attempt limit and leaving the rest of the boot on tty1.
- A text-console boot now prints actionable recovery guidance (via `/etc/issue` and the live probe's tty1 message) instead of a bare login prompt, and the troubleshooting guide documents the `neos-doctor`/Safe Graphics/snapshot recovery paths.

## [2026.12.12] - 2026-12-12

### Fixed
- Live ISO boot entries now explicitly request `graphical.target` on GRUB, Syslinux, and PXE, so the live installer path starts the desktop instead of landing at a TTY login when the image default target is overridden.

### Changed
- The live welcome screen now makes the Try/Install choice and Calamares' partition-plan confirmation explicit before installation begins.

## [2026.12.11] - 2026-12-11

### Added
- Added `zheznanohana/nekodrop` as a pinned, fetch-only upstream in `tools/upstreams.json`; it is tracked only as a Windows project and is not vendored or shipped until a maintained Linux/WSL runtime path exists.

### Fixed
- Installed boots now explicitly verify the graphical default and SDDM service wiring, and retain NeOS Plymouth theme selection through the install overlay; successful ISO builds run the QEMU mouse/installer interaction check before release publishing instead of skipping VM interaction on pushes.
- Repaired CI pre-build validation compatibility: removed remaining ShellCheck SC2337 pipe/Grep patterns, made `neos-doctor --json` safe on non-systemd hosts, rejected invalid package archives before offline repository metadata generation, and explicitly secured temporary SourceForge SSH key files while validating keys with supported `ssh-keygen` syntax.
- Offline ISO installation now embeds detached PGP signatures extracted from verified sync databases into `neos.db.tar.zst` so `SigLevel = Required` in `neos-pacstrap` succeeds without internet, and `gen-install-repo.sh` fails fast instead of silently emitting partial repositories.
- Installed systems now enable `iwd`, `systemd-resolved`, `systemd-timesyncd`, `neos-accessibility`, `pcscd.socket`, `systemd-userdbd.socket`, and Hyper-V/VMware guest units in Calamares `services-systemd.conf` (matching the live ISO units excluded from `neos-overlay.txt`), and preserve `/etc/polkit-1/rules.d` (`0750 root:polkitd`) and `/etc/snapper/configs` (`0750`) permissions during `rsync`.
- Offline live boots no longer block `pacman-init.service`, `multi-user.target`, and `graphical.target` behind `systemd-time-wait-sync.service`.
- Assisted install (`neos-autoinstall`) now parses YAML via PyYAML without stripping `#` inside quoted strings, applies `erase` to `partition.conf`, skips the redundant interactive `users` password prompt when credentials are supplied, stages `PREFILL` configs without auto-launching Calamares, and coordinates lock-safe handoff with `neos-welcome-app`.
- Hardened CI workflows: pinned `frs.sourceforge.net` SSH host keys in `.github/sourceforge_known_hosts`, gated `--privileged` ISO build containers away from untrusted fork PRs, enabled `edited` PR checks on base-branch retargeting, hardened `jules-auto-merge.yml` check aggregation, and repaired `@mention`/backtick neutralization in `summary.yml`.
- Resolved runtime edge cases across `neos-vm-graphics` (clean bare-metal migration), `neos-operations-hub` (DrKonqi configuration, live `sudo -n` privilege path, strict mode), `neos-rollback` (separate `/boot` guard and atomic `mv -T`), `neos-display-sync` (X11-only Qt scaling and udev coproc EOF handling), `neos-driver-manager`, `neos-doctor --json`, `cups-browsed` drop-in, and polyglot tools (`neosctl`, `neos-profile-audit`, `NeosDiagnostics`, `neos_tasks.rb`, `neos-sync.sh`).

### Added
- Go regression coverage for `neosctl` mirror parsing and concurrent mirror benchmarking.
- Calamares module configuration integrity checks in the Rust profile auditor.
- Comprehensive Python unit test suite in `tests/test_live_scripts.py` covering live mode detection, dynamic version extraction, and Calamares pacstrap job progress regexes.
- ZeroAir integration verification gate in `tests/verify_zeroair.sh`.
- Shairport Sync AirPlay 2 audio receiver (`shairport-sync`, `avahi`, `nss-mdns`, `nqptp`), PipeWire config `/etc/neos/shairport-sync.conf`, systemd drop-ins, `neos-shairport` CLI, and `tests/verify_shairport.sh`.
- iPhone Mirror integration (`0xCodez/iphone-mirror-windows`) under `tools/iphone-mirror/` and `/usr/share/neos/iphone-mirror/` with `neos-iphone-mirror` CLI, desktop launcher, `pyside6`/`python-av`/`python-numpy` dependencies, `tests/verify_iphone_mirror.sh`, and applied GitHub fixes (`0xCodez/iphone-mirror-windows#5` Python 3.14+/3.15 executor & `.dSYM` IPA stripping, `#3` `--debug` SETUP/timing logging, `kshyapk66-collab@b24066f` jitter buffer headroom, `Magnus-Krill/iPhone-mirror` / `UxPlay#535` empty codec-packet resilience, plus NeOS Linux PipeWire/XDG/Qt fixes).
- Multi-feature upstream tracking registry (`tools/upstreams.json`), fetch-only remote manager (`tools/neos-upstreams.sh`), and `tests/verify_upstreams.sh` gate.

### Merged
- **ZeroAir (`NimuthuGanegoda/ZeroAir`) merged into NeOS:** imported the full ZeroAir AirDrop / Quick Share wireless file sharing stack (`protocol_layer/`, `core_driver/`, `airdrop_service.py`, `background_airdrop.py`, `RESEARCH.md`, GPL-3.0 `LICENSE`) under `tools/zeroair/`, shipped the hardened Python runtime in `/usr/share/neos/zeroair/` with the `neos-zeroair` CLI and opt-in sandboxed `neos-zeroair.service`, added its official Arch Python dependencies (`python-ifaddr`, `python-libarchive-c`, `python-pillow`, `python-requests-toolbelt`, `python-zeroconf`), and documented the merger in `README.md` and `docs/architecture/ZEROAIR_INTEGRATION.md`.

## [2026.11.14] - 2026-11-14

### Fixed
- VMs with an unbound VMware VGA adapter and no DRM device can now start the X11 login manager through Xorg's VESA fallback. Previously logind reported no graphical seat, so SDDM waited without starting Xorg. After a bounded udev settle, NeOS adds a runtime-only seat rule for that exact unbound virtual adapter; systems with a bound graphics driver or a DRM device retain normal detection.
- The live desktop boot probe no longer waits for unrelated jobs behind `graphical.target`, such as network time synchronization. It reports readiness when SDDM and an active graphical live-user desktop are running, while still rejecting failed login managers, text consoles and missing desktop processes.
- Session selection now updates conflicting display-server settings in `/etc/sddm.conf`, whose values override SDDM's drop-ins. A VM selected for X11 can no longer remain on Wayland because of a primary configuration override. Updates respect INI sections and preserve authentication settings and unrelated session keys.

## [2026.11.01] - 2026-11-01

### Fixed
- Assisted installation now generates valid keyboard, locale, and password configuration, retains cidata mount records for cleanup, and restricts access to generated credentials.
- Linux overlay and script files use LF checkouts on Windows as well as Linux.
- Automatic integration merges wait for successful CI, pin the validated head commit, and respect branch protections.
- Workflow scanning now works in isolated snapshots without losing regex escapes; mirror connectivity and interactive Bash probes avoid false skips and hangs.

### Added
- Reusable audit runner with per-check logs, machine-readable results, timeouts, strict tool validation, and regression coverage for generated installer configuration and mount cleanup.

## [2026.10.17] - 2026-10-17

### Fixed
- Restored compatibility with Arch's Plasma 6.8 packages by replacing the removed `plasma-x11-session` with an Xfce X11 fallback. Plasma Wayland remains the default on supported GPUs; VMs, Safe Graphics and other drivers use Xfce. Updated installer defaults, session migration, accessibility/autoinstall startup and documentation together.
- Live VM setup no longer deletes the Plasma Wayland session, so an explicit Wayland override remains usable.
- Update notifications now pass icon and urgency options before the argument separator, so `notify-send` accepts the title and message.
- The installer now retries connectivity after an unsuccessful initial probe, allowing a delayed network connection to recover before selecting offline installation or reporting failure. An already successful probe no longer triggers a redundant check.
- Added runtime regression checks for notification arguments and delayed, unavailable, and already connected installer networks.

### Changed
- **Empty pull requests are closed instead of merged into `testing`.** Jules opened a daily "Acknowledge Architect persona directives" PR that changed no files; each was auto-merged and set off a full ISO build and release. The auto-merge workflow now closes any PR into `testing` with no changed files, with a one-line note (`tests/verify_auto_merge.sh` checks this happens before any merge).

## [2026.10.03] - 2026-10-03

Polish release: a clean, professional image from the boot menu to the installed desktop.
Every user-visible surface was walked and checked against what the image actually ships;
the plan is `reports/v2026.10.03/00-polish-plan.md`, the outcome and before/after renders
are in `reports/v2026.10.03/02-review-report.md` and `reports/v2026.10.03/screenshots/`.

### Website alignment
The OS, README and docs were checked claim by claim against the project website
(`uthsarad/NeOSweb`); the findings, including the claims the website should change,
are in `reports/v2026.10.03/website-alignment.md`.

- **Rollback now works.** The Operations Hub's rollback ran `snapper rollback`, which switches the Btrfs *default* subvolume — but NeOS mounts its root by name (`subvol=/@` in fstab and on the kernel command line), so the machine rebooted into the same system and nothing changed. The new `neos-rollback <number>` keeps the current root as `@.pre-rollback-<date>` and makes a writable copy of the snapshot the new `@`; the Hub uses it. `tests/verify_rollback.sh` exercises the restore, refusal and failure paths.
- **Snapshots are bootable from the GRUB menu** on installed systems, as the manual promises: `grub-btrfs` is installed, `grub-btrfsd` keeps a **NeOS snapshots** submenu current, and a `grub-btrfs-overlayfs` initramfs hook gives a booted read-only snapshot a temporary writable layer so it reaches the desktop. TROUBLESHOOTING documents both recovery paths.
- **Installed systems now get NeOS's GRUB settings.** Calamares' `grubcfg` ran with `overwrite: true` and no defaults, so it replaced the shipped `/etc/default/grub` with three lines: no boot-menu theme, no NeOS kernel parameters, and os-prober silently off (GRUB 2.06+ needs `GRUB_DISABLE_OS_PROBER=false`), so **Windows was missing from the boot menu on dual-boot installs**. It now edits the file in place; the timeout is 3 s so the menu and the snapshot submenu can be reached when recovering. Guarded by `verify_grub_config.sh`.
- **Wayland by default, with an automatic X11 fallback** (maintainer's decision). The new `neos-session-select.service` picks the session before SDDM starts, on the live image and installed systems: Plasma on Wayland (with a Wayland login screen on `kwin_wayland`) for Intel, AMD and proprietary NVIDIA graphics; X11 in virtual machines (KWin on Wayland stops servicing input on software rendering), with `nomodeset` / Safe Graphics (no KMS device) and on other drivers such as nouveau, where the live session used to hang. Override with `SESSION=` in `/etc/neos/session.conf` or `neos.session=` on the kernel command line; a session picked on the login screen is remembered. The static SDDM files stay on X11 as the safe floor if the service does not run. `neos-display-sync` steps aside on Wayland, where KWin handles rotation and scaling itself. Covered by `tests/verify_session_select.sh` (13 hardware/override cases).
- **The Screen Reader boot entry now makes the desktop speak.** It only started espeakup, which speaks the text consoles, so a blind user arrived at a silent Plasma desktop although Orca was installed. `neos-accessibility --session` (autostarted in the Plasma session) now turns on Plasma's screen-reader setting and starts Orca when the system was booted with `accessibility=on`; on any other boot it does nothing. **The installer is read aloud too:** Calamares runs as root, and the user's accessibility bus turned root away, so on a screen reader boot root is allowed onto that bus and `neos-welcome` hands Calamares its address (`AT_SPI_BUS_ADDRESS`, Qt accessibility forced on). **And the installed system keeps speaking:** an install from a screen reader boot writes a system-wide `/etc/xdg/kaccessrc` (Orca on for every user, switchable per user) and enables espeakup. Covered by `tests/verify_accessibility.sh`.
- **Installer slideshow without overclaims:** "Snapshot-Gated Stability … No more broken updates" is now "Updates You Can Undo" (snapshots before and after every update, roll back from the boot menu); "optimized I/O scheduling", which NeOS does not do, is replaced by its real disk-write tuning; drivers are described as preinstalled.
- **Release naming matches the website.** `os-release` reads `PRETTY_NAME="NeOS 2026.10 (Beta)"`; CI inserts the build codename (e.g. `NeOS 2026.10 (Marlin Beta)`) and sets `VERSION_CODENAME`, and stamps the same name into the installer's window and welcome page.
- **The Operations Hub no longer claims a "Stable" channel fed by staging deployments**; it says what is true: the Beta channel, straight from the Arch repositories, protected by snapshots.
- **README rewritten for the public:** the website's positioning, an accurate feature list (network install for published ISOs, the real tools), requirements and verification steps. Removed: credits for projects and personas the OS does not use (ALCI, NeoCortex, "Sovereign Core", an AI persona), "Zen kernels" (NeOS ships `linux-lts`) and a named QA lead.
- **ARCHITECTURE.md separates what ships from what is planned:** the NeOS curated/staging/stable repositories and the promotion pipeline do not exist yet and are now labelled as the target design; the core-app list matches the image (Firefox, not Brave; no Thunderbird or nomacs).

### Fixed
- **The installer's progress bar stalled for the whole package download** (uthsarad/NeOS#980). Without a terminal, pacman 6/7 print `<file> downloading...`, but the Calamares pacstrap job only recognised the older `downloading <file>...` form, so it counted no downloads; the total-packages regex also missed pacman's `Packages (N)` summary and stayed at a hard-coded 178. Both parsers are fixed, database refreshes no longer count as packages, and the job's status text lost its emoji. The new `tests/verify_installer_progress.sh` feeds the real module pacman output in the CI log's format.
- **The installer slideshow never left its first slide.** `showSlide()` mutated a QML `var` array in place, which does not notify bindings, so "Welcome to NeOS" stayed up for the whole install. It now assigns a new array; `tests/verify_ui_render.sh` renders every slide and fails if their content does not differ.
- **The welcome app's feature cards rendered empty and its buttons overflowed the window** (the card's `QFrame` style cascaded onto its labels; three 220 px buttons did not fit 860 px). Layout rebuilt; focus starts on the primary action.
- **Every user's app menu showed 16 dead launchers** (Basecamp, HEY, X, WhatsApp, Docker, Zoom, …): their commands (`neos-launch-webapp`, `xdg-terminal-exec`, `foot`, `imv`, `mpv`, `dua`) were never shipped. Removed with their 39 icons; `tests/verify_desktop_entries.sh` requires every `.desktop` command to resolve.
- **KDE's About page showed a generic logo:** `os-release` named `LOGO=neos-logo`, but no such icon existed. The logo now ships as a full `neos-logo` icon set (PNG sizes plus a scalable SVG).
- **Unreadable buttons:** white text on the `#38bdf8` accent is 2.1:1 (WCAG AA needs 4.5:1). It was used on the installer's Next button, current step, selected tab and menu item, the welcome app's primary button and the login button. All now use the dark `onAccent` text (9:1).

### Changed
- **Boot splash:** the NeOS logo with three pulsing accent dots and a clean disk-unlock prompt replaces the cartoon-cat loader (maintainer's decision). The cat frames and their generator are removed.
- **One brand palette:** accent `#38bdf8`, hover `#7dd3fc`, pressed `#0ea5e9`, `onAccent` `#0A0E1A` (`tools/palette.json`). Three files had defined three different hover/pressed pairs, and the old `#1F6FD6` lingered as tints. The installer, slideshow, login screen, welcome app, KDE colour scheme and `os-release` now agree, and `verify_palette_consistency.sh` rejects retired shades and white-on-accent text.
- **One logo, the website's:** the image now uses the NeOS website's mark (a hexagon around a dot, from `uthsarad/NeOSweb`), kept as `tools/brand/neos-logo.svg` and rendered to every size by `tools/gen-logo.py --all`. It replaces the generated "N" badge and the old blue/white swirl.
- **Brand images regenerated:** new installer welcome banner (the old one was AI swirl clip-art still carrying an image generator's watermark); BIOS boot-menu background on the night-sky theme (it was a Gothic cathedral); the login theme preview is a real headless render (`tools/render-sddm-preview.py`). The README screenshots are real renders of the current image.
- **No emoji in shipped UI:** slideshow and welcome-app icons are monochrome glyphs in the accent colour, and the login avatar is a drawn silhouette.
- **Boot menus:** the default entry reads "Start NeOS" and accessibility reads "NeOS (Screen Reader)" in both menus. GRUB gains UEFI Firmware Settings, Reboot and Power Off.
- **Cleaner new home directories:** `/etc/skel` keeps only NeOS's own autostart/ksplash settings and the Bluetooth A2DP rule. Gone: configs for 15 applications that are not installed, Omarchy branding and hook samples, GNOME Nautilus extensions, and a personal git/tmux setup that changed git's behaviour (`pull.rebase`, `rerere.autoupdate`).
- **Leaner installs:** 39 rescue-ISO or dormant-installer packages are removed (`archinstall`, `gum`, `clonezilla`, `drbl`, `irssi`, `lynx`, `mc`, `wvdial`, `refind`, `memtest86+`, …). The installed-system developer block shrinks from ~25 toolchains to `base-devel`, `python-pip`, `nodejs` and `npm`; the HANDBOOK lists one-line installs for the rest (maintainer's decision).

### Merged
- **`main` merged into `testing`** (83 persona-agent commits since Sep 12; nothing pushed to `main`). Kept from `main`: validated progress-dialog handling, a rollback progress dialog and crash-reporting opt-in in the Operations Hub; `umask 077`, input sanitising and clearer notifications in `neos-autoupdate.sh`; stderr errors, a `zstd` check and a cached key list in `build.sh`; retargeting of bot PRs aimed at `main` to `testing` in the auto-merge workflow. Also ported from the four PR-less Jules branches: `pacman --needed` for the keyring, install hints in dependency errors, and `hkps://` keyserver fetches. Dropped: `main`'s re-added 2 GiB size gate, the placebo telemetry checkbox, and root-level persona report copies.

### Removed
- **Dormant Omarchy runtime** (maintainer's decision): `usr/share/neos/neos/`, the archinstall-based installer (`usr/share/neos-iso/`, `neos-iso-install`, `neos-install-dashboard`, `neos-cidata-load`, `neos-iso-cleanup-disk`, `neos-install-diagnose-media`), `neos-debug*`, `neos-upload-log` and `profile/packages_omarchy.x86_64`. They could not run on NeOS and were copied onto every install. Restore steps are in `docs/architecture/OMARCHY_INTEGRATION.md`.
- **`graphify-out/`** (a 600 KB generated knowledge graph, committed on 2026-09-18): nothing used it, it could not be regenerated here, and it described a file tree that no longer exists. Its `graph.html` was most of the repository's HTML, which is why GitHub's language bar showed so much of it. The directory is now ignored, and the remaining design-reference HTML is marked as documentation for GitHub's language statistics.
- **Installer log upload:** Calamares sent the full installer log (hostname, user name, disk layout) to a public pastebin over plain HTTP. The log stays local; TROUBLESHOOTING says where it is.
- **The "send anonymous usage data" checkbox** in the welcome app: nothing ever collected or sent data.

### Tests and tooling
- New: `verify_accessibility.sh`, `verify_session_select.sh`, `verify_rollback.sh`, `verify_desktop_entries.sh`, `verify_package_hygiene.sh`, and `verify_ui_render.sh` (headless renders of the login theme, slideshow and welcome app; CI installs `python-pyqt6` + `qt6-declarative`).
- `verify_palette_consistency.sh` and `verify_boot_gui.sh` are extended. `verify_installer_secrets.sh` is retired along with the installer it covered.
- New generators: `tools/gen-brand-images.py`, `tools/render-sddm-preview.py`, `tools/render-installer-slides.py`. `tools/gen-logo.py --all` renders every logo copy from `tools/brand/neos-logo.svg`.
- Version bumped to `2026.10.03`.

## [2026.10.02] - 2026-10-02

Review-and-repair release. It documents the 18 commits that landed after the
2026.09.23 metadata sync without a CHANGELOG entry, then fixes what a full-tree
review found in them. The plan with evidence for every item is
`reports/v2026.10.02/00-improvement-plan.md`; the outcome is
`reports/v2026.10.02/02-review-report.md`.

### Previously undocumented (2026-09-24 – 2026-10-01)
- **Omarchy integration** (`d12ce33`, `92b9d29`, `823c3d0`): Omarchy's user configs (Hyprland, terminals, tmux, btop, starship, web-app launchers and icons), its defaults tree (`usr/share/neos/neos/`), its archinstall-based install orchestrator (`usr/share/neos-iso/`, `neos-iso-install`, `neos-install-dashboard`, `neos-cidata-load`, `neos-debug`), and the Arch `releng` live package set and boot services. All of it was rebranded to NeOS by find-and-replace. `profile/packages.x86_64` grew from ~210 to ~610 entries and was re-sorted. What is wired up and what is dormant is documented in `docs/architecture/OMARCHY_INTEGRATION.md`.
- **BitTorrent publishing** (`30e6b4b`, `4445a71`, `e0ab00c`, `477ce39`): `tools/gen-torrent.sh` (public trackers + SourceForge web seed) and `tests/verify_torrent.sh`. Releases attach the `.torrent`, and the release notes gain direct-download and torrent links.
- **Package fixes** (`4445a71`, `6a87be7`): Omarchy-only packages (`omarchy-keyring`, `omarchy-settings`, `linux-t2`, `ttfx`, `tzupdate`) removed, `libva-mesa-driver` (now part of `mesa`) and `xf86-video-vmware` removed, and `virtualbox-guest-utils-nox` dropped in favour of `virtualbox-guest-utils`, with which it conflicts.
- **Branding** (`6abd77b`, `823c3d0`): the accent colour moved from `#1F6FD6` to `#38bdf8` (palette, welcome app, Calamares SVGs/QSS, SDDM, Plymouth), and there is a new starfield wallpaper.
- **CI/test fixes**: workflow YAML repairs (`45dd228`, `477ce39`), ShellCheck findings in `neos-install-dashboard` (`e0ab00c`), and a SIGPIPE in `verify_install_repo.sh` under `pipefail` (`13e99b7`). `e9bcfdb` ("docs: palette notes") actually regenerated both Calamares manifests.
- **CodeQL autofix on the installer** (`f8738a8`, `2273312`, `ad9936b`): see the first entry under Security below. It traded a clear-text finding for silently unencrypted installs.

### Fixed
- **The ISO build failed at package installation** ("conflicting files", `build` job on uthsarad/NeOS#1068). mkarchiso copies the overlay into the root before pacstrap, and the Omarchy import had captured eight files that packages also ship: `hicolor/index.theme`, `/etc/skel/.screenrc` (`screen`), `/etc/skel/.zshrc` (`grml-zsh-config`, which installs the same grml skeleton itself), and the `lftp`, `ModemManager` and `gvim` icons. They are removed. `verify_airootfs_structure.sh` rejects them, and where a pacman files database is present it also asks pacman about every overlay file.

### Security
- **Encrypted deferred-provisioning installs no longer silently lose encryption, and no passphrase is written to disk.** The autofix stripped `encryption_password` from the credentials file the orchestrator hands archinstall. archinstall reads the passphrase only from that top-level key and drops `DiskEncryption` when it is missing (archinstall 4.5 `args.py` / `device.py`), so those installs would have come out unencrypted. Meanwhile the passphrase was still written in clear text, mode 0644, to `archinstall-user_configuration.json`. Both state files are now secret-free and created `0600` inside a `0700` directory. The passphrase is carried in memory (`InstallContext.archinstall_secrets`, kept out of `repr()`) and injected into archinstall's parsed config by `archinstall_adapter`. The LUKS key files and the Tailscale auth key are created `0600` atomically instead of being written and then `chmod`-ed. Guarded by the new `tests/verify_installer_secrets.sh` (CodeQL alert 3).
- **Fork pull requests are no longer auto-merged into `testing`.** Every push to `testing` publishes a release, so `jules-auto-merge.yml` had let anyone with a GitHub account ship code in a NeOS release. Same-repository PRs still auto-merge (with `--admin`). Fork PRs get a comment and wait for a maintainer, or for a deliberate manual run of the workflow.
- **`build-iso.yml` script injection fixed**: `${{ github.head_ref }}`, a branch name an attacker controls on a fork PR, was expanded directly into a shell script. It now goes through `env:`. The duplicated branch-suffix block and the unused `VERSION` (SC2034) are gone, and the SourceForge key is written under `umask 077`. New `tests/verify_workflow_security.sh` rejects untrusted `${{ }}` expansions in any `run:` block and runs `actionlint` when it is installed.
- **Live session: removed the releng units that conflicted with NeOS.** These were root autologin on tty1, `sshd`, and `systemd-networkd` with its socket and wait-online. NetworkManager owns networking, and networkd-wait-online held `network-online.target` until its timeout on every boot. Also removed: `cloud-init` (its NoCloud datasource reads the same `cidata` label as NeOS's autoinstall and would have applied that volume's `user-data`), and the `livecd-talk`/`livecd-alsa-unmuter`/`choose-mirror` units, which call binaries that do not exist. `livecd-talk` switched the accessibility boot entry to VT13 and then failed before switching back. New `tests/verify_live_services.sh` guards all of this and checks that every `/usr/local/bin` `Exec*` target of a shipped unit exists.

### Changed
- Release-codename step: `claude-opus-5` → `claude-opus-5-5`, `max_tokens` 300 → 1024 (Opus 5.5 always thinks, and thinking counts toward the limit), and server-side refusal fallback enabled. The static fish list still covers any failure. The torrent step now picks the newest ISO by mtime, like the upload step (M5).
- `build.sh` now changes to the repository root itself, so `sudo /path/to/NeOS/build.sh` works from any directory.
- `profile/packages.x86_64` is strictly sorted under a header that says so. Its 12 section headings no longer matched their packages after the merge's re-sort, so they were removed. `profile/pacman.conf` lost its false "Size optimization" comment (M11).
- `tools/gen-wallpaper.py` is now the generator of the shipped starfield wallpaper (verified pixel-identical; formerly `gen_wp.py` at the repo root), with `tools/wallpaper-reference.html` as its design reference.

### Removed
- `rename_omarchy.sh` and `replace_text.sh`: one-shot migration scripts. Re-running `replace_text.sh` would `sed -i` the whole overlay again.
- `etc/skel/.config/neos/omarchy/` and `etc/skel/.local/state/neos/omarchy/`: byte-identical copies left inside every new user's home by the rebrand. `verify_airootfs_structure.sh` now rejects omarchy-named overlay paths.

### Tests
- New: `verify_installer_secrets.sh`, `verify_live_services.sh`, `verify_workflow_security.sh`.
- `verify_auto_merge.sh` requires the fork refusal to come before any merge attempt. `verify_version_stamp.sh` now also checks the Go/Ruby/.NET version constants and requires a CHANGELOG section for `VERSION`.
- Version bumped to `2026.10.02` (`VERSION`, os-release, Go/Ruby/.NET literals).

## [2026.09.23] - 2026-09-23

Live-ISO fine-tuning pass: every installer path, package list and boot-time
service was audited against its upstream contract (pacstrap, Calamares,
mkarchiso, polkit sources verified). Two headline features — offline install
and cidata autoinstall — were broken end to end and are repaired below.

### Fixed (installer-critical)
- **`neos-pacstrap` passed its config in a form pacstrap does not understand** (`pacstrap -K ROOT PKGS... --config CONF`). pacstrap takes getopts short options before the root only, so `--config` became a package name; online installs merely looked fine (pacstrap fell back to the identical host config) while the offline repo was silently ignored. Now `pacstrap -K -C CONF ROOT PKGS...`, with a regression test.
- **The offline install repo contained no dependencies.** `gen-install-repo.sh` matched files against the literal package list (deleting the `base` metapackage's bash/glibc and every other dep), `pacman -Sw` skipped host-installed packages the empty target still needs, and cache reuse read `work/pkgs/`, which mkarchiso never writes (it downloads through the host cache with `pacstrap -c`). The generator now builds the full install closure (targets + groups + recursive deps, virtuals resolved), downloads it against an empty dbpath, reuses the host pacman cache, and prunes against the closure.
- **`neos-driver-manager.service` failed on every boot**: it called `kdialog` unconditionally in a pre-graphical unit. The report is now display-guarded (journal/stdout fallback), the pciutils check moved out of the pipeline subshell where `exit 1` could not abort, and the NVIDIA suggestion names the prebuilt `nvidia-open-lts`.
- **`neos-secureboot-setup` aborted signing the fallback initrd**: a cpio archive is not PE-signable, so sbsign failed under `set -e` on the success path. Only the bootloader and kernel are signed now (the sbctl/GRUB model).
- **cidata autoinstall could not mount as liveuser and leaked mounts**: `udisks2` was missing (a plain `mount` fails for liveuser), and every probe stacked a fresh mount plus tmpdir. `udisks2` is now installed (which also fixes removable-device mounting in Dolphin), mounts are idempotent (existing mounts reused, one fixed directory per label), and apply/probe release what they mounted.
- **Removed the dead `calamares -u` passthrough**: upstream Calamares has no unattended CLI switch (only `-d`/`-D`/`-T`/`-c`/`-X`; verified against upstream `main.cpp`), so `-u` was silently ignored. `neos-welcome --unattended` is gone; a complete cidata config auto-launches the installer with identity pre-filled and partitioning is still confirmed interactively — a safety property, documented as such in `AUTOINSTALL.md`.

### Added (packages — live image)
- `modemmanager` + `usb_modeswitch` + `mobile-broadband-provider-info` (ModemManager was enabled on installed systems while the package was in neither list; README and ADR-0006 promise modem support), `efitools` (promised by README, `SECURE_BOOT.md` and the setup script header), `udisks2`, `libnotify` (autoupdate failure notices were silently dead), `drkonqi` (Operations Hub crash reporting errored without it).
- `xf86-video-vmware` (the VMware X11 driver was the one guest gap), `vulkan-swrast` (software Vulkan for VMs without 3D), `libva-mesa-driver` (AMD VAAPI, complementing the Intel drivers).
- Desktop completeness: `kate`, `kcalc`, `gwenview`, `partitionmanager`, `plasma-firewall` (UFW ships enabled with no GUI), `sddm-kcm`, `print-manager` (live CUPS stack had no GUI; removed from the installed-only extras to match).
- Removed `breeze-grub` (unreferenced; both boot menus use the starfield theme from the `grub` package).

### Added (packages — installed-system only, per ADR-0006)
- `networkmanager-openvpn`, `sane`, `sane-airscan` (Ubuntu-parity VPN + scanner promise; neither is needed to install).

### Changed
- Installed systems now enable `snapper-timeline.timer` + `snapper-cleanup.timer` (the shipped snapper config asks for timeline snapshots nothing ever took) and the four VM guest agents (safe on bare metal via new `ConditionVirtualization=`/`ConditionPathExists=` drop-ins that skip — rather than fail — each agent on the wrong platform; the live session gets the same guards).
- Live session ships a passwordless PackageKit rule for `liveuser` only (Discover installs previously failed against an unauthenticatable AUTH_ADMIN prompt; the account has no password). Installed systems keep the strict rule.
- New `/etc/skel/.zshrc` (zsh is the default shell but had no baseline, so every first terminal opened the new-user wizard).
- `hashed_password` in cidata configs is now charset-validated (crypt alphabet only) since it is interpolated into a generated installer command.
- Stale comments corrected (`neos-welcome` Wayland claim, root-shell installer claim); stray `__pycache__` bytecode removed from the overlay.
- Version bumped to `2026.09.23` (`VERSION`, os-release, Go/Ruby/.NET literals).

### Tests
- `verify_pacstrap.sh`: pacstrap `-C` form regression + "every enabled vendor unit has its package in the manifest" map (14 units).
- `verify_autoinstall.sh`: dead-flag absence guards, `udisks2` presence, hashed-password rejection case.
- `verify_hardware_setup.sh`: driver-manager display guard + `nvidia-open-lts` suggestion. `verify_security_config.sh`: no initramfs signing.

## [2026.09.22] - 2026-09-22

### Added
- **Auto-merge into `testing`**: every non-draft PR targeting `testing` is approved and squash-merged automatically, with `--admin` if branch rules would block it. `main` stays manual. The workflow does not check out PR code.
- **Copy-to-RAM and Verbose live boot entries** (GRUB and Syslinux), with a 3s firmware menu so they are actually reachable. Copy-to-RAM uses `copytoram=y` so the USB stick can be removed after the image is in memory.
- **Omarchy-style cidata autoinstall** (`neos-autoinstall`): a volume labelled `cidata`/`NEOSCIDATA` (or `/run/archiso/bootmnt/neos/autoinstall/`) with `autoinstall.yaml` pre-fills Calamares, and with `erase: true` plus credentials launches it unattended. Live-only — excluded from the installed overlay.
- **`neos-doctor`** (and `neos-doctor --json`) for humans and agents: graphical.target, SDDM, failed units, firmware, virt, installer log.
- **`VERSION_ID` in `/etc/os-release`**, matching `VERSION`, so the welcome app and doctor show a real number (M10).

### Changed
- **Calamares no longer requires internet** at the welcome page (still checked, not blocking). Offline ISOs with an embedded package repo can finish without a network.
- **ISO version step accepts PR refs**: `github.ref_name` on `pull_request` is `<n>/merge`, which broke `sed` in "Generate codename and set ISO version". The step now uses the head branch and sanitises to `[A-Za-z0-9._-]`.

This entry covers the two commits that landed after the 2026.09.18 metadata sync
(`523a269`, `4fab136` — neither had a CHANGELOG entry) plus the follow-up work in
`reports/v2026.09.22/UPDATES_NEEDED.md`. That report is the authoritative list of what
was found; the items below are what changed. Open items are listed at the end.

### Changed
- **Install/print memory spikes trimmed** (`523a269`, previously undocumented): printing is now socket/path-activated (`cups.socket` + `cups.path` enabled instead of `cups.service`, so `cupsd` starts and holds RAM only on first print), the live session disables Discover's update notifier and Baloo indexing through per-user overrides in `neos-liveuser-setup` (installed systems keep both defaults), and the derived install manifest dropped the extra packages it had been re-declaring — the desktop suite (`firefox`, `discover`, `cups`, `fwupd`, `flatpak`, `dkms`, `linux-lts-headers`, `packagekit-qt6`, `broadcom-wl-dkms`) is inherited from `profile/packages.x86_64` instead, with `nvidia-open-lts` (prebuilt, for `linux-lts`) replacing the `nvidia-open-dkms` entry. That closes the 2026.09.18 audit's M1 duplication; `tests/verify_pacstrap.sh` now rejects duplicates outright.
- **ISO size limit retired in the release path** (`4fab136`, previously undocumented): `tests/verify_iso_size.sh` is gone and the CI size step with it — the ISO is published via SourceForge, which has no per-asset limit, and the 2 GiB budget no longer described reality. `README.md`, `profile/profiledef.sh`, `docs/decisions/0006-…` and `docs/architecture/PERFORMANCE.md` now describe size as a design target (download time, USB writing, live-session RAM), and the 2026.09.18 audit report carries a banner marking H1/M5/O1 as superseded-by-removal rather than resolved-by-enforcement.
- **CI and local builds now share one entrypoint** (2026.09.18 C2/O2): `build.sh` gained `--ci` and `--no-offline-repo`, and `build-iso.yml` calls `bash build.sh --ci --no-offline-repo` instead of re-implementing the build inline. The offline install repo (and its xorriso step) is explicitly a local-build feature; published ISOs install from the network, as the README already said. The duplicated "Validate ISO" step is gone because `build.sh` runs those gates itself.
- **`build.sh` is non-interactive-safe** (M8): the work-directory prompt is skipped when stdin is not a TTY (a bare `read` at EOF aborted the build through the `ERR` trap), `--ci` always clears a stale `work/`, and a partially written `*-with-repo.iso` is removed on exit/failure instead of being left for the next first-glob consumer to pick up (M5).
- **CI gates can no longer pass by skipping** (H3/O3): the `test` job installs `ruby`, `go`, `dotnet-sdk` and `pacman-contrib` and exports `REQUIRE_TOOLS=1`, so `verify_ruby_tasks.sh`, `verify_go_neosctl.sh` and `verify_csharp_diagnostics.sh` fail rather than degrading to static greps when a toolchain is missing; `verify_rust_profile_audit.sh` additionally runs `cargo test`; the .NET gate rolls forward across majors (`DOTNET_ROLL_FORWARD=Major`) so a newer SDK does not mask a real failure. Toolchain tests get a 420s budget instead of 120s.
- **Pull requests now run the gate suite and the ISO build**: `build-iso.yml` gained a `pull_request` trigger for `testing`/`main`. The `test` job previously ran only on pushes to `testing` and on manual dispatch, so the gates it enforces could not gate a change before it landed. The `build` job runs on PRs too, because publishing is already impossible from one — every release step is gated on `github.ref` being `refs/heads/{main,testing}`, and on a pull request that ref is `refs/pull/<n>/merge`. That is what lets a PR prove the image builds before it reaches `testing`; the first merge that ran the pipeline found a build failure instead (see "Fixed" below).
- **Third-party actions pinned to commit SHAs** (M4), resolved from the upstream tags through the GitHub API (not transcribed): `actions/checkout@fbc6f399…` (v5), `softprops/action-gh-release@efb35369…` (v3), `actions/labeler@b8dd2d9b…` (v6), `actions/ai-inference@a7805884…` (v2). Dependabot now keeps those pins current and its header explains the change.
- **`jules-auto-merge` lost its `--admin` fallback** (M3): a PR that cannot merge under branch protection or failing checks is left for a human, with an explanatory comment on the PR, instead of bypassing required checks.
- **Version sources synchronised**: `VERSION`, `tools/neosctl`, `tools/NeosDiagnostics` and `tools/neos_tasks.rb` all move to 2026.09.22. `neos-welcome-app` no longer hardcodes a version string (`'v2026.09'`, stale the moment it shipped) but derives it from the running system's `/etc/os-release`. Calamares' `productVersion`/`versionedName` no longer assert `2026.07`; they now carry the `Beta` release-channel label. Nothing yet stamps `VERSION` into the image — see the open items.

### Fixed
- **Shipped support URLs pointed at a fork whose Issues are disabled** (UPDATES_NEEDED §3): `/etc/os-release` (`SUPPORT_URL`, `BUG_REPORT_URL`, `HOME_URL`, `DOCUMENTATION_URL`), the Calamares branding (`supportUrl`, `knownIssuesUrl`, `productUrl`, `releaseNotesUrl`) and `iso_publisher` now name the canonical `uthsarad/NeOS`, matching the README and HANDBOOK. Every bug-report link inside an installed system previously led nowhere.
- **Boot verification is real, not decorative** (H4): the live ISO boots with `console=tty0 console=ttyS0,115200` on all six BIOS/UEFI entries, and ships `neos-boot-probe.service`, which runs only once `graphical.target` is active and writes a marker to `/dev/ttyS0`. `tests/verify_iso_smoketest.sh` was rewritten: it no longer treats a QEMU timeout (124/137) as a pass — it requires the marker within `BOOT_TIMEOUT` (default 300s), fails on panic/emergency/mount errors, and corroborates the result with a QMP screendump whose framebuffer must not be blank (distinct-colour and brightness analysis, no image libraries). KVM is used when available. The probe is excluded from the installed-system overlay manifest.
- **`tools/gen-install-repo.sh` accounting runs on every invocation**: the cached/missing calculation sat inside the download branch, so `--skip-download` could not exercise it and nothing in automation ever ran the script (the C1 regression class was only reachable from a real `sudo ./build.sh`). It now runs unconditionally and reports `--skip-download` explicitly.
- **Documentation drift**: the HANDBOOK no longer claims Calamares starts automatically (the welcome app does; Install launches Calamares) and every `airootfs/`, `grub/`, `packages.x86_64` reference is correctly rooted under `profile/`, including the wallpaper path; `docs/architecture/BOOTSTRAP.md` no longer claims `bootstrap_packages.x86_64` is consulted (nothing reads it — `buildmodes=('iso')` only); `docs/TROUBLESHOOTING.md` no longer warns about a `DatabaseRequired` setting the profile deliberately does not use.
- **`docs/README.md` restored as the documentation index**: five documents linked to `../README.md#documentation`, which resolved to a file that did not exist.
- **`CLAUDE.md` pointed at eight documents that were never committed** (`docs/orchestrator/*`, `docs/policies/DOMAIN_PACK_SPEC.md`, `docs/AGENT_MODEL_SELECTION.md`) plus a `skills/` tree; the references now point at files this repository actually contains, and state that skills/agents live in the orchestrator runtime.
- **Stale `reports/v2026.09.11/` claim made true**: the 2026.09.11 CHANGELOG said the root-level agent reports were moved into `reports/v2026.09.11/`, but the report directory did not exist on `testing` while the files sat at the repository root asserting a "Strategic Pause — do not write production code" that the project had long since ignored. The nine reports now live under `reports/v2026.09.11/` (taken from the commit where they were relocated) and the root duplicates are gone; `jules-auto-merge.yml` and `tools/neosctl` reference the real paths.

### Added
- **`tests/verify_iso_smoketest.sh` graphical-boot gate** (H4 — described under Fixed) and **`tests/verify_boot_evidence.sh`**: fails if the probe unit, its enablement symlink, the marker contract, the serial-console boot parameters or the overlay exclusion drift apart again.
- **`tests/verify_install_repo.sh`**: runs the offline-repo generator in a scratch directory with a planted cached package and a stale package, asserting the cached/missing accounting, the cleanup pass and a zero exit status — the first automated execution of that script (Arch-only, skips elsewhere).
- **`tests/verify_repo_urls.sh`**: shipped `os-release`/branding/publisher URLs must name the canonical repository and must not name the fork.
- **`tests/verify_docs_links.sh`**: every relative link in every tracked markdown file must resolve.
- **Manifest duplicate check and installer-job dedup**: `tests/verify_pacstrap.sh` now rejects duplicate entries inside `neos-packages.txt` and `profile/packages.x86_64` (the derived manifest was never checked at all). The `neospacstrap` Calamares job existed as two byte-identical hand-maintained copies — Calamares searches `/usr/lib/calamares/modules` before `/etc/calamares/modules`, so a fix applied to the first copy would silently not be the one that ran. The module now lives once in `/usr/lib` (the copy `profiledef.sh` grants `0:0:755`), with the `/etc` entries demoted to relative symlinks; the test fails if a divergent second copy reappears.
- `profile/install-repo/` is gitignored — the offline repo is build scratch and was previously left untracked-but-visible inside the tree on failure.

### Fixed (found by the first CI run that executed `build.sh`)
- **`build.sh` aborted at the end of every successful build** — `yes "" | mkarchiso` under `set -o pipefail`: when mkarchiso exits it stops reading, `yes` dies of SIGPIPE (141), and the pipeline's status became the script's. The `ERR` trap then failed the build moments after mkarchiso had finished. The pre-unification CI build worked around this with `set +e +o pipefail` + `${PIPESTATUS[1]}`; `build.sh` never had that, and nobody noticed because CI was not running the script at all. This is the first defect surfaced *by* the C2 unification — the tested artefact and the developer artefact are the same file now, so a bug in it is visible.
- **The UEFI half of the boot gate never ran in CI**: `edk2-ovmf` was not installed, so the smoke test reported `[INFO] SKIPPED: no OVMF firmware found` — the GRUB/EFI boot entries (the ones carrying `console=ttyS0`) were never executed anywhere. CI now installs `edk2-ovmf`, and the test hands OVMF a **throwaway copy** of its variable store (`OVMF_VARS`) instead of the system image, which is what the firmware's flash driver expects.
- **The ISO-version step died instantly on pull requests** — it built its branch suffix from `github.ref_name`, which on a `pull_request` event is `123/merge`; the slash terminated the `sed` expression that writes `iso_version` into `profiledef.sh` ("unknown option to `s`", exit 1). It now uses the PR's head branch and sanitises the suffix to `[A-Za-z0-9._-]` for any event (`main` and `testing` keep exactly the suffix they had).
- **Smoke-test timeout now scales with the accelerator**: `BOOT_TIMEOUT` defaults to 300s with KVM but 900s without it, because CI runners fall back to QEMU's TCG interpreter, where a full Plasma live boot takes several times longer. The 300s assumption (and the comment claiming GitHub runners expose `/dev/kvm`) would have reported a slow-but-healthy boot as a dead one.
### Open items (unchanged, deliberately not decided here)
- **Display version** (M10): `VERSION` is the single release version, but nothing reads it at build time — `/etc/os-release` carries no `VERSION_ID` (upstream behaviour, unchanged) and the Calamares branding carries a channel label, so `neos-welcome-app` falls back to `PRETTY_NAME` and shows "NeOS" rather than a number. Stamping `VERSION` into the image (os-release and/or branding) needs the build to write into a profile copy, which is real build-path work and cannot be verified here without a toolchain.
- **UFW rule set** (M6) and **installed-system repository trust verification** (M7) need a maintainer decision about which services (mDNS, network printing, KDE Connect) an installed NeOS should allow by default.
- **Unattended end-to-end Calamares install test** (O4): CI now proves the live desktop renders, but no automated test installs to a disk image yet.
- **`graphify-out/` is a 2026-09-18 snapshot** and has not been regenerated: it is missing 43 files that exist in the tree and still references the report paths that moved. Regenerate it with the graphify tool before treating it as current.

## [2026.09.18] - 2026-09-18

### Changed
- **Release metadata synchronized**: bumped the project version and the embedded versions reported by the Go CLI and .NET diagnostics tool to `2026.09.18`.
- **Architecture documentation corrected**: clarified that NeOS supports x86_64 only, matching the shipped profile and architecture audit.
- **Security and CI maintenance**: documented the recent hardening, release-tagging, and SourceForge publishing updates.
- **Documentation drift corrected**: README and CONTRIBUTING no longer claim CI builds on `main` (it triggers on `testing`), the README's offline-install claim now states the condition under which it holds, ADR 0006 names the shipped `nvidia-open-dkms` package and points at the real size gate, and the Handbook's clone URL, build command and `profile/` paths were corrected.
- **Archived audits marked superseded**: `docs/archive/DEEP_AUDIT.md` and `docs/archive/ISO_BUILD_FIX.md` carry banners noting that their `DatabaseRequired` claim no longer matches the shipped configuration.
- **CI permissions scoped per job** (`build-iso.yml`): the workflow is read-only by default and the `build` job opts into `contents: write` only for release creation.
- **ShellCheck coverage widened**: scripts are selected by shebang rather than `*.sh`, so the extensionless privileged scripts in `profile/airootfs/usr/local/bin/` are now linted (67 scripts, up from 51).

### Fixed
- **`tools/gen-install-repo.sh` aborted every local build**: `((CACHED_COUNT++))`, `((REUSED_COUNT++))` and `((CLEANED++))` were standalone statements under `set -e`, and a post-increment returns the pre-increment value — so the first increment from 0 returned status 1 and terminated the script. Since `build.sh` calls it unguarded behind an `ERR` trap, `sudo ./build.sh` died at the offline-repo step on every normal build. Converted to assignment form.
- **Online installs preferred unverified packages**: `neos-pacstrap` prepended an unsigned `SigLevel = Optional TrustAll` local repo above `/etc/pacman.conf`, and pacman takes a package from the first repo that provides it — so a stale, unverified copy from the boot medium outranked the signed current package from the mirrors. The local repo is now offline-only, matching the script's documented "always latest" contract for online mode.
- **ShellCheck findings in two privileged scripts**: quoting in `neos-driver-manager`'s exit trap (SC2016/SC2064), and in `neos-operations-hub` five indirect `$?` checks (SC2181), two trap expansions (SC2064) and an unquoted `dbus-send` command substitution (SC2046/SC2086).

### Added
- **Regression guard for bare arithmetic increments**: `tests/verify_shell_arithmetic.sh` scans every shell script for standalone `((VAR++))`/`((VAR--))`, which abort a `set -e` script on the first increment from 0. Verified to match the buggy forms and to ignore `if ((i++))`, `((i++)) || true` and `VAR=$((VAR+1))`.
- **ISO size release gate**: `tests/verify_iso_size.sh` enforces the 2048 MiB budget that README, `profiledef.sh`, PERFORMANCE.md and ADR 0006 all describe as enforced but nothing actually checked. Runs in CI's Validate ISO step; override with `MAX_ISO_MIB`. *(Superseded 2026.09.22 — the gate was removed; see the entry above.)*
- **Dependabot configuration**: weekly updates for GitHub Actions plus the Cargo and Go toolchain modules, so the floating action tags used by the release workflow stay current and visible.
- **Project knowledge graph** in `graphify-out/`: 372 nodes, 422 edges, 77 communities over all code and documentation, with god nodes, cohesion scores and an integrity diagnostic. Committed deliberately; `.gitignore` previously excluded it.
- **Deep audit report**: `reports/v2026.09.18/AUDIT_AND_RECOMMENDATIONS.md` documents the findings above, the fixes applied, what was deliberately left alone, and four open decisions (offline-repo vs size budget, build-path unification, real toolchain gates, boot/install verification).

## [2026.09.11] - 2026-09-11

### Changed
- **Audit consolidation (single source of truth)**: profile auditing is now owned exclusively by `tools/neos-profile-audit` (Rust), which is a strict superset of every removed implementation and the only auditor CI actually executes.
  - Removed the five duplicate auditors in `tools/polyglot/` (Kotlin, Swift, Common Lisp, Haskell, Free Pascal) and their verification gate `tests/verify_polyglot_languages.sh`.
  - Removed the duplicate `audit` command from `tools/neosctl` (Go); the CLI keeps its unique concurrent `rank-mirrors` feature, and `verify_go_neosctl.sh` now builds the tool, guards against the duplicate returning, and exercises mirror-ranking dispatch.
  - Replaced the Ruby `audit_profile` duplicate in `tools/neos_tasks.rb` with an ownership guard; `rake audit` and `ruby tools/neos_tasks.rb audit` now verify auditor ownership instead of re-implementing the audit. Removed the polyglot toolchain packages (`kotlin`, `sbcl`, `clisp`, `ghc`, `fpc`) from the installed-system developer manifest since their only consumers were the removed duplicates.
  - `tools/NeosDiagnostics` (C#) is retained: it audits a distinct domain (security sysctl, ZRAM tuning, pacman signature posture), not the profile.
- **Duplicate report relocation**: the eight root-level agent reports (`ARCHITECT_REPORT.md`, `ARCHITECT_SCOPE.json`, `BOLT_REPORT.md`, `PALETTE_REPORT.md`, `RISK_REPORT.md`, `SENTINEL_REPORT.md`, `SPECIALIST_GUIDANCE.json`, `STRATEGIC_DIRECTIVE.md`) moved to `reports/v2026.09.11/`, ending the parallel append-to-root duplication of the versioned report history.
- **Install manifests refreshed**: regenerated `neos-packages.txt`/`neos-overlay.txt` via `tools/gen-manifests.sh`, picking up `usr/local/bin/chcon` which had silently drifted out of the committed overlay manifest (the exact stale-manifest regression class documented in the 2026.07.03 and 2026.08.18 audits).
- **README / .gitattributes**: tooling table and Linguist rules updated for the consolidation.

### Fixed
- **Repo hygiene**: added `.gitignore` rules for .NET `bin/`/`obj/` build artifacts so local `tools/NeosDiagnostics` builds can no longer pollute `git status` or get committed.

### Added
- **Manifest drift guard**: `tests/verify_manifest_drift.sh` regenerates `neos-packages.txt`/`neos-overlay.txt` via `tools/gen-manifests.sh` in an isolated copy of `profile/` and fails if the committed copies differ (also checks the AUTO-GENERATED headers). CI's pre-build test loop picks it up automatically; this closes the loop on the CWE-436 stale-manifest drift class documented in the 2026.07.03 and 2026.08.18 audits, which CI previously masked because the build job always regenerates before building.

### Cleaned Up
- **Repository hygiene (unslop)**: removed decorative emojis from README.md, all documentation files (ARCHITECTURE.md, ROADMAP.md, PERFORMANCE.md, BOOTLOADER.md, user-guide docs, archive docs), shell scripts (build.sh, gen-*.sh, tests/*), profile configs (pacman.conf, grub, sysctl.d, systemd units), and source code (Rust, Go, C#).
- **Test output standardization**: replaced emojis in test output messages with standard [PASS]/[FAIL]/[WARN]/[INFO] prefixes for consistent, scriptable output.
- **Archive documentation**: cleaned up emojis and placeholder references in historical audit reports (DEEP_AUDIT.md, AUDIT_ACTION_PLAN.md, ISO_BUILD_FIX.md) while preserving their archival value.

## [2026.09.08] - 2026-09-08

### Fixed
- **`neos-welcome` root-execution block** (Sentinel, HIGH): the welcome GUI script now refuses to run as root, closing a privilege-boundary gap in the live-session welcome flow.
- **Calamares dummy `chcon` warnings**: added a no-op `chcon` shim to `profile/airootfs/usr/local/bin/` (with matching `profiledef.sh` permission entry and `verify_airootfs_structure.sh` coverage) so Calamares stops logging spurious SELinux-context warnings on a system that has no SELinux.
- **Licensing dialog horizontal scroll**: welcome app's licensing dialog no longer scrolls sideways.

### Changed
- **Welcome app accessibility**: added visible keyboard focus styles to the welcome app's buttons (Palette).
- **Operations Hub**: minor update to `neos-operations-hub`.

### Notes
- This entry consolidates 55 upstream commits (PRs #900–#954) pulled from `origin/main`; the remainder were governance/strategic-directive bookkeeping (Phase 5–8 validation-pause acknowledgements) with no functional impact.

## [2026.08.18] - 2026-08-18

### Added
- **Polyglot Language Toolchains & Implementations**:
  - **Developer Toolchains**: Added `kotlin`, `sbcl`, `clisp`, `ghc` (Haskell), and `fpc` (Free Pascal) to installed-system developer package manifests in `tools/gen-manifests.sh`.
  - **Polyglot Audit Suite (`tools/polyglot/`)**: Implemented native NeOS profile auditors across Kotlin (`NeosAudit.kt`), Swift (`NeosAudit.swift`), Common Lisp (`neos_audit.lisp`), Haskell (`NeosAudit.hs`), and Free Pascal (`neos_audit.pas`).
  - **Verification Gate**: Added `tests/verify_polyglot_languages.sh` testing execution across all polyglot runtimes with graceful static validation fallbacks.
- **Modern Language Tooling Stack**:
  - **Go CLI Utility (`tools/neosctl/`)**: High-performance Go tool for profile auditing, multi-threaded mirror latency benchmarking via goroutines, and distribution metadata reporting.
  - **C# .NET Compliance & Diagnostics Inspector (`tools/NeosDiagnostics/`)**: Modern .NET 8 cross-platform engine validating security sysctl posture, ZRAM performance flags, package signature policies, and JSON report generation.
  - **Ruby Task Runner & Automation Suite (`tools/neos_tasks.rb` & `Rakefile`)**: Idiomatic Ruby task runner for profile auditing, manifest generation, and verification test orchestration.
  - **Verification Test Gates**: Added `tests/verify_go_neosctl.sh`, `tests/verify_csharp_diagnostics.sh`, and `tests/verify_ruby_tasks.sh` to the test suite.

### Changed
- **Official Arch Linux Mirrorlist Refresh**: Updated `profile/airootfs/etc/pacman.d/neos-mirrorlist` to the latest official HTTPS mirrorlist from archlinux.org with prioritized global CDN and Tier-1 mirrors (`geo.mirror.pkgbuild.com`, `fastly.mirror.pkgbuild.com`, `mirror.fcix.net`, `mirrors.kernel.org`, `mirror.osbeck.com`).
- **Modernized Upstream Package Dependencies**:
  - Replaced legacy `p7zip` with upstream official Arch package `7zip` in `profile/packages.x86_64`.
  - Replaced `iptables-nft` with modern unified `iptables` package in `profile/packages.x86_64`.
  - Updated NVIDIA driver target in `tools/gen-manifests.sh` to `nvidia-open-dkms` for LTS kernel compatibility.
- **Manifest Synchronization**: Regenerated `profile/airootfs/etc/calamares/neos-packages.txt` and `profile/airootfs/etc/calamares/neos-overlay.txt`.

## [2026.07.03] - 2026-07-03

### Added
- **Deep repository & build audit** (`reports/v2026.07.03/deep-audit-report.md`): full audit of the archiso profile, build scripts, airootfs overlay, Calamares config, CI workflow, tests, and tooling, judged against the ArchWiki Archiso article and Ubuntu LiveCDCustomization image-hygiene practices. 3 High / 7 Medium / 6 Low findings with file:line evidence, an ArchWiki+Ubuntu compliance matrix, and a 14-item fix backlog. Headline findings: dormant kiosk installer path that could re-impose passwordless login on installed systems if re-enabled; CI gates weakened with `|| true`; `neos-secureboot-setup` never copied to installed systems; dead i686/aarch64 package lists enforced by the Rust profile audit.
- `tools/gen-build-conf.sh` and `tools/gen-manifests.sh`: single source of truth for the build pacman.conf and the Calamares netinstall manifests, now called by both `build.sh` and CI. **Fixes a High-severity issue found during remediation: CI never regenerated `neos-packages.txt`/`neos-overlay.txt`, so systems installed from CI-built ISOs silently missed every overlay file added after the last committed manifest** (including `neos-secureboot-setup`, the snapshot pacman hooks, and the Plymouth logo).
- `profile/airootfs/etc/mkinitcpio.d/linux-lts.preset` (ArchWiki pattern): builds only the archiso initramfs image, skipping the redundant fallback image (smaller ISO, faster build). Live-only — excluded from the installed-system overlay.
- CI releases now ship `SHA256SUMS` alongside the ISO.
- Regression test: `neos-liveuser-setup.service` must stay unsandboxed (sandboxing it silently breaks live autologin); the check ignores comments and fails if any `ProtectSystem`/`ProtectHome`/`PrivateTmp`/`NoNewPrivileges` directive reappears.

### Added
- **Offline install support**: `tools/gen-install-repo.sh` downloads every package from `neos-packages.txt` into a local pacman repo that `build.sh` embeds on the ISO at `/neos/pkg/` (outside the SquashFS, via xorriso). `neos-pacstrap` now installs hybrid: fresh packages from the network when online, from the on-ISO repo when offline — installation no longer requires internet.

### Changed (boot experience)
- **Plymouth splash redesigned** (supersedes the cat-only layout below): NeOS wordmark + tagline top-third, animated cat centred, pulsing dot indicator and status text beneath — Ubuntu-style polish, still no logo image and no KDE splash. Calamares slideshow (`show.qml`), SDDM theme, and welcome app refreshed to match; slideshow keeps keyboard-focus border and accessibility roles.
- **The cat IS the boot screen now**: removed the NeOS logo from the Plymouth splash — the animated cat alone, dead centre, transparent frames over the plain navy background. The unused theme `logo.png` was deleted (Calamares keeps its own branding logo).
- **KDE/Plasma login splash disabled**: `etc/skel/.config/ksplashrc` (`Engine=none`, `Theme=None`) ships to the live user and installed users, so the Plymouth cat is the only boot screen — no second splash after SDDM login. Guarded by `tests/verify_boot_gui.sh`.

### Fixed
- **Boot/installer logo rendered as a black box**: the NeOS badge (`logo.png` in the Plymouth theme and Calamares branding) shipped with an alpha channel but every pixel opaque — a black square with white corner remnants baked in, visible over the navy gradient on the boot splash and in the installer sidebar. Cut the circular badge out with an anti-aliased alpha mask (`tools/fix-branding-alpha.sh`, ImageMagick — reproducible, no Pillow needed).
- **Boot cat sat on a grey box**: the committed `cat-NN.png` frames predated `tools/gen-bootlogo-frames.py` and carried an opaque `#31384C` rectangle from an older pipeline, even though the source `loader-cat.gif` is fully transparent. Regenerated all 32 frames from the GIF (composite disposal, per-cel trim, 2× Lanczos, centred on a shared 328×328 transparent canvas — same layout rules as the Python generator).
- **Removed the dormant kiosk installer path** (`liveuser-setup.conf`, `neos-install-identity`): orphaned since the public-installer switch, it would have re-imposed a passwordless autologin identity on installed disks if ever re-wired. Also removed the orphaned `neos-installer-partition.sh` (its Btrfs subvolume scheme contradicted the active `mount.conf`) and the broken, unwired `neos-restore-module.qml` (used a `Process` QML type no import provides), plus their tests.
- **CI quality gates restored**: `verify_mkinitcpio.sh` and `verify_qml_enhancements.sh` no longer run under `|| true` — both pass and can now fail the build. ISO-dependent tests remain in the build job where an ISO exists.
- **Overlay manifest hygiene**: live-only mechanics are now excluded from the installed-system overlay (`/root/*` including the build-time `customize_airootfs.sh` — which mkarchiso deletes from the ISO, so its manifest entry would have failed the Calamares rsync — plus `pacman-init.service`, `etc-pacman.d-gnupg.mount`, and `etc/mkinitcpio.d/`).
- Pacman post-snapshot hook now pairs with the newest *pre* snapshot specifically instead of the newest snapshot of any type (concurrent timeline/autoupdate snapshots could mis-link the pair).
- Duplicate liveuser creation removed from `neos-liveuser-setup`: the runtime branch drifted from the build-time `customize_airootfs.sh` (different shell path and groups); the script now fails loudly if the build-time user is missing.
- `gen-vm-appliance.sh` randomizes the VirtualBox NIC MAC (template shipped a fixed one — two NeOS VMs on one LAN segment collided).
- Stale comment in `profile/pacman.conf` claiming the installed system must switch to `DatabaseRequired` (the opposite is deliberate and enforced by the profile audit); publisher URL in `profiledef.sh` aligned with os-release.

### Changed
- **Releases now tag from the `VERSION` file** (`v<VERSION>-b<run>`) instead of the bare CI run number, and the release body carries the matching CHANGELOG section.
- Dropped the never-built i686/aarch64 package lists (Arch dropped i686 in 2017; no aarch64 port exists — `profiledef.sh` builds x86_64 only). `tools/neos-profile-audit` and tests now audit only the shipped architecture.
- `build.sh` warns that the local build mutates the host keyring (use a container for hermetic builds, as CI does).

## [2026.07.02] - 2026-07-02

### Fixed
- **Off-center / wobbling boot cat**: The source GIF anchors the cat in the top-left of its canvas, so the generated frames kept it pinned up-left of center and it jittered as each frame's content size changed. Re-trimmed all 32 `cat-NN.png` frames to their visible pixels and re-centered them on a uniform 320×320 transparent canvas, so the loader cat now sits perfectly centered and stable. Updated `tools/gen-bootlogo-frames.py` to crop-and-center frames on regeneration.

### Changed
- **Faster, Windows-11-style boot**: Eliminated the visible boot-menu wait so the machine drops straight into the animated splash. GRUB now uses `timeout=0` with `timeout_style=hidden` (menu still reachable by holding ESC/SHIFT/F8); the syslinux/BIOS path drops from a 1s to a 0.5s `TIMEOUT` (any keypress still halts the countdown via `MENU IMMEDIATE`). Boot internals were already tuned for speed (squashfs `zstd -22` for smallest size at codec-constant decompress speed, Plymouth `ShowDelay=0` for instant splash), so no rebuild-time regression.

## [2026.07.01] - 2026-07-01

### Fixed
- **Stuck mouse cursor in live session**: The live ISO autologged into the Wayland Plasma session (`Session=plasma`), contradicting the project's X11-everywhere decision. On GPUs that cannot get hardware GL (marginal/hybrid GPUs, NVIDIA/nouveau, non-3D VMs), KWin-Wayland composites via llvmpipe and stops servicing input, freezing the cursor. Switched live autologin to the X11 session (`Session=plasmax11`) in `sddm.conf.d/autologin.conf`.
- **Calamares welcome page missing info buttons**: `welcome.conf` had all `show*Url=false` and `branding.desc` carried no URL strings, so no Support / Known-Issues / Release-Notes links rendered. Enabled the buttons and populated the URLs from os-release.
- **Dead installer instance**: Removed an orphaned `liveuser` shellprocess instance left in `settings.conf` after the earlier public-installer switch.

### Added
- **NeOS logo branding**: Integrated the official NeOS "neo" badge. Added a transparent-background `logo.png` to the Plymouth theme and refreshed the Calamares `logo.png` / `welcome.png` branding assets from the source artwork.

### Changed
- **Windows-11-style boot splash**: Reworked the Plymouth `neos.script` layout so the NeOS logo sits centered just above the vertical middle with the animated cat acting as a spinner below it (LUKS prompt below the cat). Previously the cat sat dead-center with no logo.
- Bumped branding version string to 2026.07.

## [2026.06.29] - 2026-06-29

### Fixed
- **GRUB theme**: Starfield theme's selected-menu-entry highlight was broken. The theme referenced a `blob_*.png` 9-slice pixmap set, but only `blob_w.png` was shipped; additionally, `selected_item_color` was set to `#000` (same as normal items), rendering the selected entry near-invisible. Fixed by removing the broken pixmap reference, setting `selected_item_color` to `#3465a4` (Arch blue) for clear visual feedback, and deleting the orphaned `blob_w.png` file. Boot menu selection is now clearly visible.

### Added
- **Firmware updates**: `fwupd` installed system-wide for hardware firmware management.
- **Accessibility suite**: Added `orca`, `speech-dispatcher`, `espeak-ng`, `espeakup`, and `brltty` to the live image (speech stack only; kept minimal for ISO size). Added `neos-accessibility` oneshot systemd service that detects the `accessibility=on` kernel cmdline parameter and starts espeakup, enabling screen-reader support in the live session. The prior `accessibility=on` boot entry was a dead promise (no packages shipped); this release delivers functional accessibility.
- **Flatpak support**: `flatpak` installed system-wide, providing a working backend for the already-shipped Discover app store.
- **CJK fonts**: `noto-fonts-cjk` added to the installed system (not the live image, to respect the 2 GiB ISO size constraint).
- **NVIDIA support**: `nvidia-dkms` added to the installed system, pairing with existing `dkms` and `linux-lts-headers` for seamless NVIDIA GPU driver compilation during post-install.
- **Secure Boot helpers**: Added `sbctl`, `mokutil`, and `efitools` to the installed system, plus `neos-secureboot-setup` user-initiated helper script using sbctl's own-keys model (post-install, not auto-wired to avoid brick risk). Documented in new `docs/SECURE_BOOT.md`. Live USB still requires Secure Boot to be disabled (no MS-signed shim shipped).
- **Hardware and connectivity**: Added `thermald` (Intel thermal management), `modemmanager` (WWAN support), `networkmanager-openvpn` (VPN UI in NetworkManager), `sane` and `sane-airscan` (scanner support). `thermald` and `modemmanager` are enabled on the installed system via Calamares services-systemd module.

### Changed
- ISO package discipline: Only the minimal a11y speech stack was added to the live squashfs (`profile/packages.x86_64`); all other new capabilities (fwupd, flatpak, CJK fonts, nvidia-dkms, Secure Boot helpers, etc.) are installed network-pacstrapped at installation time from `neos-packages.txt`, keeping the ISO under the 2 GiB GitHub release limit with comfortable margin.

## [2026.06.24] - 2026-06-24

### Fixed
- **Critical**: Live ISO no longer hangs at "Terminate Plymouth Boot Screen". The image shipped only the Wayland Plasma session (`plasma-desktop`) with no X11 session installed at all, and autologged straight into Wayland. On GPUs/VMs where the Wayland session cannot start (notably NVIDIA/nouveau), autologin failed silently and boot stalled at the Plymouth handoff. Now ship `plasma-x11-session` + `xorg-server`, force SDDM onto X11 (`DisplayServer=x11`), and autologin into the `plasmax11` session — the portable path a live installer needs. Wayland remains selectable from SDDM where supported.
- The installed system now also defaults to the X11 Plasma session, so a machine whose GPU could not start Wayland in the live environment does not hit the same hang after installation.

## [2026.06.23] - 2026-06-23

### Fixed
- **Critical**: Calamares now starts. The `alci-calamares` package (last built Feb 2025) links the removed `libyaml-cpp.so.0.8` and fails on current Arch (yaml-cpp 0.9) with exit 127. Replaced it with `calamares-garuda` from the Garuda repo — an actively-rebuilt Calamares that tracks current Arch libraries, provides `calamares`, and pulls no `qt6-webengine` (no ISO size impact). NeOS continues to supply its own `/etc/calamares` settings, modules, and branding.
- **Critical**: "Install NeOS" no longer fails silently. On the live Wayland session the launcher hardcoded `DISPLAY=:0` (often wrong under XWayland), did not pass `XAUTHORITY`, and discarded all errors — so clicking Install showed only a "Starting…" popup and then nothing. The launcher now uses the session's real `DISPLAY`/`XAUTHORITY`, verifies Calamares is present, and surfaces any startup failure via a dialog instead of failing silently. (This is what exposed the `libyaml-cpp` error above.)

- **Critical**: ISO no longer exceeds the 2 GiB GitHub release limit, which was blocking automated releases since V158. Switched squashfs compression from `zstd -19` to `xz` with the x86 BCJ filter for a significantly better compression ratio (trades a slightly slower live-boot for fitting under the limit with comfortable margin).
- Btrfs installs now create a snapper-compatible subvolume layout (`@`, `@home`, `@cache`, `@log`, `@.snapshots`). Previously no subvolumes were created, so snapshot/rollback of the root filesystem could not work despite being a headline feature. Added `modules/mount.conf`.
- `users.conf` now actually grants the `network` and `lp` groups (the prior CHANGELOG claimed these but they were missing).

### Added
- Build-time installer verification (`tests/verify_iso_calamares_libs.sh`): after the airootfs is built the build chroots in and confirms every Calamares shared library resolves and `calamares --version` runs. This gates the build, so a broken installer (e.g. a soname break) fails CI instead of being released.
- Smoke test now exercises the UEFI/OVMF boot path in addition to BIOS, uses more RAM, and fails on kernel panic / emergency-mode / root-mount errors.

### Changed
- Calamares is now sourced from the Garuda repo (`[garuda]`) instead of `alci_repo`. See the build `pacman.conf`.
- Excluded additional datacenter/server-only NIC and HBA firmware from the live image (qed, bnx2x, bnx2, dpaa2, cavium, cnn55xx) — hardware never present on desktops/laptops — to reclaim space in `linux-firmware`.
- Post-install cleanup removes the dangling `neos-liveuser-setup.service` symlink and uninstalls the now-orphaned Calamares package from the installed system.

## [2026.06] - 2026-06-22

### Fixed
- **Critical**: Users created by Calamares now get proper groups (wheel, video, audio, storage, power, network, lp, input) - previously empty
- **Critical**: NetworkManager, SDDM, Bluetooth, and CUPS services now enabled on installed system
- **Critical**: Autoupdate service no longer blocked by overly strict systemd sandboxing (ProtectSystem=full prevented pacman from writing to /usr)
- **Critical**: CI test failures now properly fail the build instead of being silently ignored
- Fixed unpackfs.conf exclude path inconsistencies
- Fixed command injection vulnerability in autoupdate notification system
- Fixed SUID core dump leak (fs.suid_dumpable 2 -> 0)
- Fixed deprecated SSH `ChallengeResponseAuthentication` directive
- Fixed placeholder os-release URLs pointing to neos.example
- Fixed test assertions for updated security values and file layout
- Fixed GRUB test expecting old menuentry names
- Removed alci_repo from installed system pacman.conf (only needed during build)
- Replaced `iptables` with `iptables-nft` to avoid conflicts with ufw

### Added
- Firefox browser (replaces Falkon as default)
- Full KDE Plasma 6 experience: systemsettings, kinfocenter, spectacle, gwenview, okular, kate, kcalc, bluedevil, plasma-systemmonitor
- Vulkan drivers: vulkan-radeon, vulkan-intel, vulkan-swrast
- KDE desktop integration: kwallet-pam, kde-gtk-config, breeze-gtk, xdg-desktop-portal-kde, ffmpegthumbs, kdegraphics-thumbnailers, kio-extras
- CJK font support (noto-fonts-cjk)
- System tools: fwupd, inxi, pacman-contrib, rsync, exfatprogs, alsa-utils, rtkit
- Man pages and bash-completion for better terminal experience
- SSH rate limiting (MaxAuthTries, ClientAliveInterval)
- GRUB accessibility boot option
- Syslinux accessibility boot option
- 6-slide installer slideshow showcasing stability, performance, security, hardware, and desktop features
- Kernel SysRq safe recovery subset (sync, remount-ro, reboot)

### Changed
- Squashfs compression switched from xz to zstd level 15 for significantly faster boot
- GRUB timeout reduced from 15s to 5s
- GRUB boot entries renamed for clarity (removed "Install" prefix)
- Boot parameters now include loglevel=3 and systemd.show_status=auto for cleaner boot
- Welcome app redesigned with professional dark UI and NeOS branding
- Installer slideshow expanded from 1 to 6 informative slides
- Default user shell set to zsh (matching live environment)
- Branding version updated to 2026.06
- Installed system pacman.conf now includes Color, VerbosePkgLists, ILoveCandy
- Locale and man page stripping removed from pacman.conf (was breaking non-English users)
- Root shell messages updated to reference GUI installer instead of archinstall
- Desktop setup script now configures default browser and user directories

### Removed
- Falkon browser (replaced by Firefox)
- Deprecated xf86-video-intel and xf86-video-fbdev/vesa drivers (mesa handles all modern hardware)
- Stale xf86-video-* legacy DDX drivers

## [Unreleased - Prior]

- Fixed documentation URLs to point to https://github.com/uthsarad/NeOS
- Initialized CHANGELOG.md following the 'Keep a Changelog' format
- Fixed `pacman.conf` build blocker (resolved missing repository error).
- Added ISO size validation in CI workflows.
- Updated documentation to clarify x86_64 as the primary supported architecture.
- Improved build verification script robustness against missing `pyyaml`.
- Initial project scaffolding.
