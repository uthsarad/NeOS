# CI Repair Report

STATUS: APPROVED

- Added invalid-package preflight handling to `tools/gen-install-repo.sh` before `repo-add`.
- Changed the SourceForge upload key validation to supported `ssh-keygen` syntax and explicitly enforced mode `0600` on temporary key and known-host files.
- Removed remaining ShellCheck SC2337 pipe/Grep patterns across accessibility, autoinstall, boot GUI, security, pacstrap, and doctor scripts.
- Made `neos-doctor --json` suppress systemctl output on hosts without `/run/systemd/system`.
- `bash tests/verify_accessibility.sh` passed.
- `bash tests/verify_autoinstall.sh` passed.
- `bash tests/verify_boot_gui.sh` passed.
- `bash tests/verify_pacstrap.sh` passed.
- `bash tests/verify_security_config.sh` passed.
- `bash tests/verify_upstreams.sh` passed.
- `REQUIRE_TOOLS=1 bash tests/verify_shellcheck.sh` passed across 111 scripts.
- `bash tests/verify_install_repo.sh` passed against a local `repo-add` validation stub; this environment does not provide Arch `pacman` or `repo-add`.
- Complete suite: all 74 `tests/verify_*.sh` scripts passed under `set -euo pipefail`.

## Files changed

- `.github/workflows/build-iso.yml`
- `tests/verify_install_repo.sh`
- `tools/gen-install-repo.sh`
- `CHANGELOG.md`

report: /workspaces/NeOS/reports/v2026.12.11/06-ci-repair-report.md
