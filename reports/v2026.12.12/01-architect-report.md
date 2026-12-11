# Architecture Report

- Make the live ISO feel like a graphical live installer from first boot: reach a usable desktop and present a clear, safe Install NeOS path instead of a TTY login.
- Replace any stale cat-era splash or welcome assets with the current NeOS visual identity; keep branding consistent across boot and installer surfaces.
- Treat a graphical boot failure as a diagnosable failure, not a successful TTY fallback; retain explicit recovery paths for unsupported hardware and accessibility.
- Preserve Calamares partition confirmation, the existing Try NeOS path, and unattended-install safeguards; validate boot wiring and the user-facing installer surface.
