# NekoDrop upstream tracking

## Validator findings

STATUS: APPROVED

- `bash tests/verify_upstreams.sh` — PASS; 4 upstreams validate, CLI listing works, and every configured remote has `pushurl=DISABLED`.
- `bash tests/verify_docs_links.sh` — PASS; all 140 relative documentation links resolve.
- `REQUIRE_TOOLS=1 bash tests/verify_shellcheck.sh` — PASS across 111 scripts.
- `git diff --check` — PASS.
- NekoDrop is pinned to `b8173a9ac5766c9a1c46d295ccb93404c7dcbef2` (`main`, GPL-2.0) in fetch-only mode. No source was vendored or packaged; the Windows-only/no maintained Linux or WSL runtime boundary is documented.
- The five checked forks were all behind the pinned upstream commit, with `ahead_by=0`: Hephaestus1127 (494 behind), xiaohei2333 (442), brandy2015 (105), xiaomage-023 (86), and nolanr2023-commits (74). They are stale ancestors and were not added as upstreams.

## Files changed

- `VERSION`
- `CHANGELOG.md`
- `profile/airootfs/etc/os-release`
- `tools/upstreams.json`
- `tests/verify_upstreams.sh`
- `docs/architecture/APPLE_INTEROP.md`
- `README.md`
- `tools/NeosDiagnostics/NeosDiagnostics.csproj`
- `tools/NeosDiagnostics/SecurityInspector.cs`
- `tools/neosctl/main.go`
- `tools/neos_tasks.rb`
- `reports/v2026.12.11/04-nekodrop-upstream-report.md`
- `tests/verify_boot_gui.sh`
- `tests/verify_calamares_defaults.sh`
- `tests/verify_display_sync.sh`
- `tests/verify_manifest_drift.sh`
- `tests/verify_pacstrap.sh`
- `tests/verify_rollback.sh`
- `profile/airootfs/usr/local/bin/neos-display-sync`
- `profile/airootfs/usr/local/bin/neos-secureboot-setup`
