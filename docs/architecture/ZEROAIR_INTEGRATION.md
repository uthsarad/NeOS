# ZeroAir Integration

[← Documentation index](../README.md)

[ZeroAir](https://github.com/NimuthuGanegoda/ZeroAir) — an open Apple AirDrop and
Android Quick Share (AirDrop-interoperable) wireless file sharing project built on
[OpenDrop](https://github.com/seemoo-lab/opendrop) and
[OWL](https://github.com/seemoo-lab/owl) — has been merged directly into NeOS.

## Repository & Image Layout

| Component | Path | Role |
| :--- | :--- | :--- |
| Full ZeroAir source tree | [`tools/zeroair/`](../../tools/zeroair/) | Protocol layer (`protocol_layer/`), background service (`airdrop_service.py`), C AWDL/libpcap driver (`core_driver/`), research notes (`RESEARCH.md`), and GPL-3.0 license (`LICENSE`). |
| Shipped Python runtime | `profile/airootfs/usr/share/neos/zeroair/` | Runtime copy of `protocol_layer/opendrop/`, `airdrop_service.py`, and `LICENSE` installed into `/usr/share/neos/zeroair/` on live and installed systems. |
| NeOS CLI wrapper | `profile/airootfs/usr/local/bin/neos-zeroair` | User-facing CLI exposing `find`, `receive`, `send`, `service`, and `status`. |
| Opt-in systemd unit | `profile/airootfs/etc/systemd/system/neos-zeroair.service` | Sandboxed (`DynamicUser=yes`, `ProtectSystem=strict`, `ProtectHome=yes`, `PrivateTmp=yes`, `NoNewPrivileges=yes`) background daemon. Disabled by default. |
| Verification gate | [`tests/verify_zeroair.sh`](../../tests/verify_zeroair.sh) | Verifies source/overlay parity, permissions, service hardening, documentation, syntax, and unit tests. |

## Usage

Check runtime dependencies and installation state:

```bash
neos-zeroair status
```

Discover nearby AirDrop / Quick Share peers (replace `wlan0` with `awdl0` when running an AWDL daemon):

```bash
neos-zeroair find -i wlan0
```

Receive incoming files into the current directory:

```bash
neos-zeroair receive -i wlan0 -n "$(hostname)"
```

Send a file to a discovered peer (index, ID, or hostname from `neos-zeroair find`):

```bash
neos-zeroair send -i wlan0 -r 0 -f /path/to/file
```

### Opt-in Background Daemon

`neos-zeroair.service` is intentionally disabled by default so NeOS does not open
inbound network listeners unless you choose to run it. To configure and start it:

```bash
sudo mkdir -p /etc/neos
printf 'NEOS_ZEROAIR_INTERFACE=wlan0\nNEOS_ZEROAIR_PORT=8771\n' | sudo tee /etc/neos/zeroair.conf
sudo systemctl enable --now neos-zeroair.service
```

Received files are stored in `/var/lib/neos-zeroair/received` and generated
certificates in `/var/lib/neos-zeroair/state`.

## Hardening Applied During Merger

- **Archive extraction protection:** `protocol_layer/opendrop/server.py` enables
  libarchive's `EXTRACT_SECURE_NODOTDOT`, `EXTRACT_SECURE_SYMLINKS`, and
  `EXTRACT_SECURE_NOABSOLUTEPATHS` flags to block path-traversal and symlink escapes.
- **Native Arch dependency compatibility:** `profile/packages.x86_64` ships the
  official Arch `extra` Python packages (`python-ifaddr`, `python-libarchive-c`,
  `python-pillow`, `python-requests-toolbelt`, `python-zeroconf`), and
  `opendrop/client.py` provides a stdlib magic-byte/`mimetypes` fallback when the
  PyPI-only `fleep` module is not installed.
- **Service isolation:** `neos-zeroair.service` runs under `DynamicUser=yes` with
  `StateDirectory=neos-zeroair`, empty `CapabilityBoundingSet`, and full NeOS
  systemd sandboxing.

## Networking & Firewall Notes

- AirDrop uses IPv6 link-local addressing, mDNS (`UDP/5353`), and HTTPS
  (default `TCP/8771`).
- Because NeOS enables UFW with deny-incoming defaults, allow mDNS and port
  `8771/tcp` on trusted local networks before receiving files.
- Full Apple AWDL peer-to-peer transfers outside a shared Wi-Fi network require an
  AWDL interface (`awdl0`); CMake sources for `core_driver/` and `owl/` are included
  under [`tools/zeroair/core_driver/`](../../tools/zeroair/core_driver/).

## License

The merged ZeroAir, OpenDrop, and OWL components are licensed under the
[GNU General Public License v3.0](../../tools/zeroair/LICENSE).
