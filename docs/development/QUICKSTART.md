# Developing and testing NeOS

Work from the repository root on Linux. The README links to `uthsarad/NeOS`
for upstream releases and support; a fork's Actions and artifacts belong to
that fork. Check the repository name before comparing build results.

## Fast checks, no root or ISO

Use Bash, GNU coreutils, util-linux, Python 3 with PyYAML, and ShellCheck.
The maintenance tests substitute temporary directories and commands for real
package transactions. Rollback tests use Linux atomic directory exchange on a
scratch filesystem; they do **not** require a Btrfs host.

```bash
bash tests/verify_runtime_regressions.sh
bash tests/verify_rollback.sh
bash tests/verify_pacstrap.sh
bash tests/verify_installer_progress.sh
bash tests/verify_manifest_drift.sh
bash tests/verify_shellcheck.sh
```

Edit `profile/packages.x86_64` or `profile/airootfs/`, then run
`bash tools/gen-manifests.sh` to regenerate the two `neos-*.txt` manifests
under `profile/airootfs/etc/calamares/`. Review their diffs. Edit the Python
Calamares jobs in `profile/airootfs/usr/lib/calamares/modules/`; the entries in
`etc/calamares/modules/` are symlinks.

`rake test:all` uses Ruby, Rake and GNU `timeout`. It excludes the two post-build
checks. Run `python3 tools/audit.py` for the wider audit; the canonical profile
auditor is Rust (`tools/neos-profile-audit`). For CI parity use the Arch Linux
tool list in [build-iso.yml](../../.github/workflows/build-iso.yml), including
Go, Rust, Ruby and .NET, and set `REQUIRE_TOOLS=1`. A missing-tool warning
is not evidence that a runtime check passed.

## Build and installed-system test

Use a disposable Arch environment: `build.sh` runs as root and updates host
package databases and keyrings. Install archiso, squashfs-tools and zstd;
offline builds also require xorriso, bsdtar and repo-add. For the boot gates
install QEMU x86 and edk2-ovmf. Use a clean `work/` for a release candidate.

```bash
sudo ./build.sh --ci --no-offline-repo   # CI equivalent; clears work/
sudo ./build.sh --ci                     # also embeds offline packages
```

Each invocation stages its own image under `out/` and promotes it only after
validation. Old ISOs in `out/` are not deleted. CI requires BIOS and UEFI;
local builds without `--ci` can skip missing boot tools. Read the test output.

On a graphical Linux desktop with QEMU, qemu-img, xorriso and space for a
48 GiB sparse disk, run **without sudo**:

```bash
bash tools/test-installed-vm.sh out/NAME-OF-IMAGE.iso
```

Append `--offline` to disconnect the virtual NIC for an offline ISO test.
This opt-in BIOS test uses 6 GiB guest RAM. Choose Erase Disk on the only
virtual disk, Btrfs, no encryption, and restart from Calamares. Sign in on
both subsequent boots and run the command printed by the host in the guest
terminal. The installer ISO is detached. A non-bootable check CD supplies the
probe; it verifies the desktop, services, mounts, Snapper, rollback and the
restored root after reboot. The disk is discarded on exit. **Never run the
guest probe on your workstation.** This interactive test is separate from
the unattended live-image CI gate.
