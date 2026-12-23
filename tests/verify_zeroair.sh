#!/bin/bash
# Verify the ZeroAir merger into NeOS (source tree, overlay parity, CLI,
# systemd hardening, Arch package dependencies, documentation, and unit checks).
set -euo pipefail

cd "$(dirname "$0")/.."

SRC_ROOT="tools/zeroair"
OVERLAY_ROOT="profile/airootfs/usr/share/neos/zeroair"
CLI_BIN="profile/airootfs/usr/local/bin/neos-zeroair"
UNIT_FILE="profile/airootfs/etc/systemd/system/neos-zeroair.service"
PACKAGES="profile/packages.x86_64"
PROFILEDEF="profile/profiledef.sh"
FAIL=0

echo "Verifying ZeroAir integration in NeOS..."

REQUIRED_FILES=(
    "$SRC_ROOT/LICENSE"
    "$SRC_ROOT/README.md"
    "$SRC_ROOT/RESEARCH.md"
    "$SRC_ROOT/airdrop_service.py"
    "$SRC_ROOT/background_airdrop.py"
    "$SRC_ROOT/core_driver/CMakeLists.txt"
    "$SRC_ROOT/core_driver/include/owl_driver.h"
    "$SRC_ROOT/core_driver/src/owl_driver.c"
    "$SRC_ROOT/protocol_layer/setup.py"
    "$SRC_ROOT/protocol_layer/opendrop/__init__.py"
    "$SRC_ROOT/protocol_layer/opendrop/cli.py"
    "$SRC_ROOT/protocol_layer/opendrop/client.py"
    "$SRC_ROOT/protocol_layer/opendrop/config.py"
    "$SRC_ROOT/protocol_layer/opendrop/server.py"
    "$SRC_ROOT/protocol_layer/opendrop/util.py"
    "$SRC_ROOT/protocol_layer/opendrop/certs/apple_root_ca.pem"
    "$OVERLAY_ROOT/LICENSE"
    "$OVERLAY_ROOT/airdrop_service.py"
    "$OVERLAY_ROOT/protocol_layer/opendrop/__init__.py"
    "$OVERLAY_ROOT/protocol_layer/opendrop/cli.py"
    "$OVERLAY_ROOT/protocol_layer/opendrop/client.py"
    "$OVERLAY_ROOT/protocol_layer/opendrop/config.py"
    "$OVERLAY_ROOT/protocol_layer/opendrop/server.py"
    "$OVERLAY_ROOT/protocol_layer/opendrop/util.py"
    "$OVERLAY_ROOT/protocol_layer/opendrop/certs/apple_root_ca.pem"
    "$CLI_BIN"
    "$UNIT_FILE"
    "docs/architecture/ZEROAIR_INTEGRATION.md"
)

for f in "${REQUIRED_FILES[@]}"; do
    if [[ ! -f "$f" ]]; then
        echo "[FAIL] Missing required ZeroAir file: $f"
        FAIL=1
    fi
done
(( FAIL )) || echo "  [PASS] all required ZeroAir source and overlay files exist"

if diff -ru "$SRC_ROOT/protocol_layer/opendrop" "$OVERLAY_ROOT/protocol_layer/opendrop" >/dev/null \
    && cmp -s "$SRC_ROOT/airdrop_service.py" "$OVERLAY_ROOT/airdrop_service.py" \
    && cmp -s "$SRC_ROOT/LICENSE" "$OVERLAY_ROOT/LICENSE"; then
    echo "  [PASS] overlay ZeroAir runtime matches tools/zeroair source"
else
    echo "[FAIL] overlay ZeroAir runtime has drifted from tools/zeroair"
    FAIL=1
fi

if [[ -x "$CLI_BIN" ]] && grep -q '\["/usr/local/bin/neos-zeroair"\]="0:0:755"' "$PROFILEDEF"; then
    echo "  [PASS] neos-zeroair executable and profiledef.sh permission entry verified"
else
    echo "[FAIL] neos-zeroair missing executable bit or profiledef.sh 0:0:755 entry"
    FAIL=1
fi

for pkg in libarchive libpcap python-ifaddr python-libarchive-c python-pillow python-requests python-requests-toolbelt python-zeroconf; do
    if ! grep -qx "$pkg" "$PACKAGES"; then
        echo "[FAIL] missing ZeroAir dependency '$pkg' in $PACKAGES"
        FAIL=1
    fi
done
(( FAIL )) || echo "  [PASS] all ZeroAir Arch dependencies are listed in $PACKAGES"

if grep -qi 'ZeroAir' README.md && grep -qi 'merg' README.md; then
    echo "  [PASS] README.md documents the ZeroAir merger"
else
    echo "[FAIL] README.md does not mention the ZeroAir merger"
    FAIL=1
fi

# Verify security hardening in server archive extraction
if grep -q 'EXTRACT_SECURE_NODOTDOT' "$OVERLAY_ROOT/protocol_layer/opendrop/server.py" \
    && grep -q 'EXTRACT_SECURE_SYMLINKS' "$OVERLAY_ROOT/protocol_layer/opendrop/server.py" \
    && grep -q 'EXTRACT_SECURE_NOABSOLUTEPATHS' "$OVERLAY_ROOT/protocol_layer/opendrop/server.py"; then
    echo "  [PASS] OpenDrop server enables libarchive path-traversal protections"
else
    echo "[FAIL] OpenDrop server is missing libarchive secure extraction flags"
    FAIL=1
fi

# CodeQL: "Use of insecure SSL/TLS version" and "Clear-text logging of
# sensitive information". AirDrop accepts self-signed peers, but the handshake
# never negotiates below TLS 1.2 and no request header value reaches the log.
OPENDROP_OVERLAY="$OVERLAY_ROOT/protocol_layer/opendrop"
if [[ "$(grep -cF 'ctx.minimum_version = ssl.TLSVersion.TLSv1_2' "$OPENDROP_OVERLAY/config.py")" -eq 2 ]]; then
    echo "  [PASS] OpenDrop TLS contexts require TLS 1.2 or newer"
else
    echo "[FAIL] OpenDrop TLS contexts do not pin minimum_version to TLS 1.2"
    FAIL=1
fi

if grep -qF '{self.headers}' "$OPENDROP_OVERLAY/server.py"; then
    echo "[FAIL] OpenDrop server logs raw HTTP header values"
    FAIL=1
else
    echo "  [PASS] OpenDrop server logs header names only"
fi

# Verify CLI help and status work cleanly against the overlay runtime
HELP_OUT="$(NEOS_ZEROAIR_HOME="$PWD/$OVERLAY_ROOT" bash "$CLI_BIN" --help)"
if [[ "$HELP_OUT" == *"Usage: neos-zeroair"* ]]; then
    echo "  [PASS] neos-zeroair --help works"
else
    echo "[FAIL] neos-zeroair --help returned unexpected output"
    FAIL=1
fi

STATUS_OUT="$(NEOS_ZEROAIR_HOME="$PWD/$OVERLAY_ROOT" bash "$CLI_BIN" status)"
if [[ "$STATUS_OUT" == *"Protocol layer: present"* ]]; then
    echo "  [PASS] neos-zeroair status reports bundled protocol layer"
else
    echo "[FAIL] neos-zeroair status did not detect bundled protocol layer"
    FAIL=1
fi

# Verify Python syntax across all ZeroAir scripts and run dependency-free unit checks
PYTHONDONTWRITEBYTECODE=1 python3 -B - <<'PY'
import ast
import pathlib
import sys
import types

roots = [
    pathlib.Path("tools/zeroair"),
    pathlib.Path("profile/airootfs/usr/share/neos/zeroair"),
]
py_files = []
for root in roots:
    for path in sorted(root.rglob("*.py")):
        source = path.read_text(encoding="utf-8")
        ast.parse(source, filename=str(path))
        py_files.append(path)
assert py_files, "No Python files checked"

# Stub optional third-party modules so pure-Python helpers are tested even when
# runtime libraries are not installed on the test host.
for mod_name in ("ifaddr", "libarchive", "libarchive.entry", "libarchive.ffi",
                 "libarchive.write", "libarchive.read", "libarchive.extract",
                 "PIL", "zeroconf"):
    if mod_name not in sys.modules:
        stub = types.ModuleType(mod_name)
        if mod_name == "PIL":
            stub.ExifTags = types.SimpleNamespace(TAGS={})
            stub.Image = types.SimpleNamespace()
        elif mod_name == "libarchive.entry":
            stub.ArchiveEntry = object
            stub.new_archive_entry = lambda: None
        elif mod_name == "libarchive.ffi":
            for attr in (
                "ARCHIVE_EOF", "entry_clear", "entry_sourcepath",
                "entry_update_pathname_utf8", "read_disk_descend",
                "read_next_header2", "write_data", "write_finish_entry",
                "write_get_bytes_per_block", "write_header",
            ):
                setattr(stub, attr, None)
        elif mod_name == "libarchive.write":
            stub.ArchiveWrite = object
            stub.new_archive_read_disk = lambda *a, **kw: None
        elif mod_name == "zeroconf":
            stub.IPVersion = types.SimpleNamespace(V6Only=None)
            stub.ServiceBrowser = object
            stub.ServiceInfo = object
            stub.Zeroconf = object
        sys.modules[mod_name] = stub

sys.path.insert(0, str(pathlib.Path("profile/airootfs/usr/share/neos/zeroair/protocol_layer").resolve()))
from opendrop.cli import canonicalize_email, canonicalize_phone
from opendrop.client import _detect_file_type

assert canonicalize_email("User+Tag@Example.COM") == "user@example.com"
assert canonicalize_phone("+1 (555) 123-4567") == "15551234567"

png_info = _detect_file_type(b"\x89PNG\r\n\x1a\n" + b"\x00" * 16, "sample.png")
assert png_info.mime == ["image/png"]
assert png_info.type == ["image"]

zip_info = _detect_file_type(b"PK\x03\x04" + b"\x00" * 16, "archive.zip")
assert zip_info.mime == ["application/zip"]
assert zip_info.type == ["archive"]

print(f"  [PASS] syntax verified for {len(py_files)} Python files and pure-Python ZeroAir unit tests passed")
PY

if (( FAIL )); then
    echo "[FAIL] ZeroAir integration verification failed."
    exit 1
fi
echo "[PASS] ZeroAir integration verified."
