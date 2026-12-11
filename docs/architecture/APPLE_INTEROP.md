# Apple & Cross-Device Interoperability (ZeroAir, Shairport Sync, iPhone Mirror & NekoDrop)

[← Documentation index](../README.md)

NeOS ships an integrated suite of open-source wireless sharing, AirPlay audio, and
iPhone screen-mirroring tools built on Linux-native PipeWire, Avahi, and systemd.
NekoDrop is tracked separately as a Windows-only upstream and is not part of that suite.

## Components Overview

| Feature | NeOS Tool / Service | Source / Package | License |
| :--- | :--- | :--- | :--- |
| AirDrop / Android Quick Share file sharing | `neos-zeroair`, `neos-zeroair.service` (opt-in) | Merged from [`NimuthuGanegoda/ZeroAir`](https://github.com/NimuthuGanegoda/ZeroAir) into [`tools/zeroair/`](../../tools/zeroair/) & `/usr/share/neos/zeroair/` | [GPL-3.0](../../tools/zeroair/LICENSE) |
| AirPlay 2 wireless audio receiver | `neos-shairport`, `shairport-sync.service` (user/system drop-in) | Arch `extra`: `shairport-sync`, `avahi`, `nss-mdns`, `nqptp` + `/etc/neos/shairport-sync.conf` | MIT / GPL-2.0 / LGPL-2.1 |
| AirPlay iPhone screen mirroring + optional USB control | `neos-iphone-mirror`, Desktop menu launcher | Integrated from [`0xCodez/iphone-mirror-windows`](https://github.com/0xCodez/iphone-mirror-windows) into [`tools/iphone-mirror/`](../../tools/iphone-mirror/) & `/usr/share/neos/iphone-mirror/` | [GPL-3.0](../../tools/iphone-mirror/LICENSE) |
| NekoDrop upstream tracking (not shipped) | None | Fetch-only tracking entry for [`zheznanohana/nekodrop`](https://github.com/zheznanohana/nekodrop); `tools/nekodrop/` is a reserved target path and is not checked out | GPL-2.0 |

### NekoDrop boundary

NekoDrop is a Windows-only project. NeOS has no maintained Linux/WSL runtime path
for it, so the repository records its pinned upstream commit only: NekoDrop is not
vendored, packaged into the ISO, launched, or supported as a NeOS feature. The
`upstream-nekodrop` remote exists for fetch-only upstream tracking.

---

## 1. Shairport Sync (AirPlay 2 Audio Receiver)

NeOS installs **Shairport Sync** (`shairport-sync`), **Avahi** (`avahi`, `nss-mdns`),
and **NQPTP** (`nqptp`) from the official Arch Linux `extra` repository, paired with a
PipeWire-native configuration at `/etc/neos/shairport-sync.conf` (kept under `/etc/neos/`
to avoid conflicting with the package-owned `/etc/shairport-sync.conf`) and systemd
drop-ins for both user and system units.

### Usage

```bash
neos-shairport status     # Check binaries, config and service state
neos-shairport enable     # Enable avahi-daemon + nqptp (system) and shairport-sync (user)
neos-shairport start      # Start AirPlay 2 audio receiver for the current session
neos-shairport stop       # Stop the user receiver
neos-shairport firewall   # Print UFW rules for local-network AirPlay 2 traffic
```

### References

- Shairport Sync: <https://github.com/mikebrady/shairport-sync>
- NQPTP (AirPlay 2 PTP timing daemon): <https://github.com/mikebrady/nqptp>
- Avahi (mDNS/DNS-SD): <https://github.com/avahi/avahi>

---

## 2. iPhone Mirror (AirPlay Screen Mirroring & USB Control)

NeOS integrates [`0xCodez/iphone-mirror-windows`](https://github.com/0xCodez/iphone-mirror-windows),
providing a frameless, rounded iPhone-shaped AirPlay screen-mirroring receiver with sound,
automatic portrait/landscape rotation, screenshots, and optional USB mouse/keyboard control
via [Appium WebDriverAgent](https://github.com/appium/WebDriverAgent) and `usbmuxd`.

### Usage

Launch from the KDE Plasma application menu (**NeOS iPhone Mirror**) or terminal:

```bash
neos-iphone-mirror                  # Start floating AirPlay screen-mirroring receiver
neos-iphone-mirror --debug          # Enable DEBUG logging for AirPlay SETUP & timing
neos-iphone-mirror --port 7001      # Use a custom RTSP port (e.g. alongside Shairport Sync)
neos-iphone-mirror --status         # Verify Python/Qt/FFmpeg/PipeWire runtime status
neos-iphone-mirror control doctor   # Diagnose optional USB WebDriverAgent control
```

> **Coexistence with Shairport Sync:** Both AirPlay 2 audio (`shairport-sync`) and
> `neos-iphone-mirror` default to TCP port `7000`. If Shairport Sync is active on port
> `7000`, `neos-iphone-mirror` automatically falls back to a free port (or pass
> `--port 7001`).

### Upstream GitHub Fixes & Linux Adaptations Applied

Every upstream community fix and Linux adaptation applied to [`tools/iphone-mirror/`](../../tools/iphone-mirror/)
and `/usr/share/neos/iphone-mirror/` is listed below:

| Fix / Adaptation | Reference | Files | Summary |
| :--- | :--- | :--- | :--- |
| Python 3.14+/3.15 `run_in_executor` startup crash fix | [`0xCodez/iphone-mirror-windows#5`](https://github.com/0xCodez/iphone-mirror-windows/pull/5) (`neomafo88@974b0aa`, fixes [`#2`](https://github.com/0xCodez/iphone-mirror-windows/issues/2)) | `iphone_mirror/airplay.py` | Explicitly imports and binds `concurrent.futures.ThreadPoolExecutor` so `asyncio.BaseEventLoop.run_in_executor` does not crash at FairPlay decryption on Python 3.14+/3.15. |
| Strip `.dSYM` debug symbols from WebDriverAgent `.ipa` | [`0xCodez/iphone-mirror-windows#5`](https://github.com/0xCodez/iphone-mirror-windows/pull/5) (`neomafo88@d88b5e8`) | `iphone_mirror/control/usb.py` | Filters any path segment ending in `.dSYM` in `_ipa_member()` so codesigning does not fail with `macho sign/edit failed (-40)`. |
| `--debug` flag & redacted AirPlay SETUP / NTP timing logging | [`0xCodez/iphone-mirror-windows#3`](https://github.com/0xCodez/iphone-mirror-windows/pull/3) (`botnick:debug-logging`) | `iphone_mirror/__main__.py`, `iphone_mirror/airplay.py` | Adds `--debug` CLI flag, logs redacted SETUP plist structures (`_describe_plist` replaces raw key bytes with `<N bytes>`), and logs NTP timing replies to diagnose iOS 17/27 connection stalls. |
| Smoother Wi-Fi audio jitter buffer | [`kshyapk66-collab/iphone-mirror-windows@b24066f`](https://github.com/kshyapk66-collab/iphone-mirror-windows/commit/b24066f) | `iphone_mirror/audio.py` | Raises audio prebuffer (`150 ms`), max buffer (`600 ms`), and output latency (`"high"`) to prevent Wi-Fi jitter dropouts. |
| iOS 27 empty/truncated codec config packet guard | [`Magnus-Krill/iPhone-mirror` `PORTING.md`](https://github.com/Magnus-Krill/iPhone-mirror/blob/main/linux/PORTING.md), [`FDH2/UxPlay#535`](https://github.com/FDH2/UxPlay/issues/535), [`FDH2/UxPlay#540`](https://github.com/FDH2/UxPlay/issues/540) | `iphone_mirror/video.py`, `iphone_mirror/airplay.py` | Safely ignores short/empty `ptype == 1` codec config packets and validates SPS/PPS bounds before unpacking, alongside typeless `TEARDOWN` handling. |
| Native Linux PipeWire / PulseAudio PCM playback fallback | NeOS Linux port | `iphone_mirror/audio.py` | Automatically streams raw 44.1 kHz stereo `s16le` PCM to `pw-play` (PipeWire) or `pacat` (PulseAudio) when PyPI-only `sounddevice` is absent. |
| Linux XDG paths, `QDesktopServices` log opener & X11/Wayland keysym fix | NeOS Linux port | `iphone_mirror/config.py`, `iphone_mirror/ui.py`, `iphone_mirror/control/usb.py` | Stores config/logs under `$XDG_CONFIG_HOME/neos-iphone-mirror`, replaces Windows-only `os.startfile` with `QDesktopServices.openUrl`, restricts Windows `VK_*` fallback to `win32` (preventing `Ctrl+K` / `VK_ADD` keysym collision on Linux), and provides Linux `pip` guidance for optional `pymobiledevice3`. |

### Additional Upstream Credits & Licenses

- `0xCodez/iphone-mirror-windows`: <https://github.com/0xCodez/iphone-mirror-windows> ([GPL-3.0](../../tools/iphone-mirror/LICENSE))
- PlayFair FairPlay decryption port: [playfair-LICENSE.md](../../tools/iphone-mirror/licenses/playfair-LICENSE.md) (GPL-3.0)
- AirPlay protocol references credited by upstream:
  - [`openairplay/airplay2-receiver`](https://github.com/openairplay/airplay2-receiver)
  - [`omarroth/doubletake`](https://github.com/omarroth/doubletake)
  - [`appium/WebDriverAgent`](https://github.com/appium/WebDriverAgent)
- ZeroAir integration notes: [ZEROAIR_INTEGRATION.md](ZEROAIR_INTEGRATION.md) (`NimuthuGanegoda/ZeroAir`, `seemoo-lab/opendrop`, `seemoo-lab/owl`)

---

## 3. Multi-Feature Upstream Tracking

NeOS tracks each integrated feature against its own fetch-only upstream repository via
[`tools/upstreams.json`](../../tools/upstreams.json) and
[`tools/neos-upstreams.sh`](../../tools/neos-upstreams.sh) (all feature remotes are
configured with `pushurl = DISABLED` so NeOS commits can never be pushed upstream by
mistake):

```bash
bash tools/neos-upstreams.sh list           # Show tracked feature upstreams & pinned SHAs
bash tools/neos-upstreams.sh setup-remotes  # Configure fetch-only upstream-* remotes
bash tools/neos-upstreams.sh check          # Check if any upstream has newer commits
bash tools/neos-upstreams.sh fetch          # Fetch all feature upstream branches locally
```

---

## 4. Firewall Notes (UFW)

NeOS ships UFW enabled with deny-incoming defaults. On trusted local networks where you
want to receive AirPlay audio (`neos-shairport`), AirPlay screen mirroring
(`neos-iphone-mirror`), or AirDrop transfers (`neos-zeroair`), allow mDNS and the
corresponding local ports:

```bash
sudo ufw allow 5353/udp comment 'mDNS (Avahi / AirPlay / AirDrop)'
sudo ufw allow 319:320/udp comment 'AirPlay 2 PTP timing (NQPTP)'
sudo ufw allow 5000/tcp comment 'AirPlay 1 RTSP'
sudo ufw allow 7000:7001/tcp comment 'AirPlay 2 / iPhone Mirror RTSP'
sudo ufw allow 6001:6011/udp comment 'Shairport Sync RTP audio'
sudo ufw allow 8771/tcp comment 'ZeroAir AirDrop HTTPS'
```
