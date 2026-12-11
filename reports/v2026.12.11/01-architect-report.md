# Architecture Report

- This is a release-metadata update, not an application architecture change.
- Advance the canonical version from `2026.11.14` to `2026.12.11`.
- Synchronize the live-system `os-release` fields and changelog release section.
- Publishing remains branch-driven: `testing` produces prereleases and `main` remains for the official public release.
- No new modules, APIs, schemas, or security surfaces are introduced.

## GUI-first boot follow-up

- Keep the existing graphical default and NeOS Plymouth logo; verify both are selected and preserved into installed systems via `neos-overlay.txt`.
- Preserve Calamares' installed-target desktop check, which refuses to finish successfully if SDDM or `graphical.target` is missing.
- Run the existing live QEMU interaction test automatically after successful ISO builds and require it to pass before release publishing.
- Resolve the downloaded ISO directory from the artifact's checksum location because PR artifacts and release bundles preserve different path layouts.
- Preserve the manual workflow-dispatch path for testing an artifact from a prior run.
- Do not add a new boot theme, desktop, or installer flow; the screenshots show a mismatch between the captured system and the already-configured NeOS assets.
