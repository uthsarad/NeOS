#!/bin/bash
# Verify 0xCodez/iphone-mirror-windows integration, applied GitHub fixes,
# Linux/PipeWire adaptations, FairPlay crypto vectors, and documentation refs.
set -euo pipefail

cd "$(dirname "$0")/.."

SRC_ROOT="tools/iphone-mirror"
OVERLAY_ROOT="profile/airootfs/usr/share/neos/iphone-mirror"
CLI_BIN="profile/airootfs/usr/local/bin/neos-iphone-mirror"
DESKTOP_FILE="profile/airootfs/usr/share/applications/neos-iphone-mirror.desktop"
PACKAGES="profile/packages.x86_64"
PROFILEDEF="profile/profiledef.sh"
FAIL=0

echo "Verifying iPhone Mirror integration in NeOS..."

REQUIRED_FILES=(
    "$SRC_ROOT/LICENSE"
    "$SRC_ROOT/licenses/playfair-LICENSE.md"
    "$SRC_ROOT/iphone_mirror/__main__.py"
    "$SRC_ROOT/iphone_mirror/airplay.py"
    "$SRC_ROOT/iphone_mirror/audio.py"
    "$SRC_ROOT/iphone_mirror/config.py"
    "$SRC_ROOT/iphone_mirror/discovery.py"
    "$SRC_ROOT/iphone_mirror/video.py"
    "$SRC_ROOT/iphone_mirror/ui.py"
    "$SRC_ROOT/iphone_mirror/control/usb.py"
    "$SRC_ROOT/tests/test_fairplay.py"
    "$SRC_ROOT/tests/fairplay_vectors.json"
    "$OVERLAY_ROOT/LICENSE"
    "$OVERLAY_ROOT/licenses/playfair-LICENSE.md"
    "$OVERLAY_ROOT/iphone_mirror/__main__.py"
    "$OVERLAY_ROOT/iphone_mirror/airplay.py"
    "$OVERLAY_ROOT/iphone_mirror/audio.py"
    "$OVERLAY_ROOT/iphone_mirror/config.py"
    "$OVERLAY_ROOT/iphone_mirror/video.py"
    "$OVERLAY_ROOT/iphone_mirror/ui.py"
    "$OVERLAY_ROOT/iphone_mirror/control/usb.py"
    "$CLI_BIN"
    "$DESKTOP_FILE"
    "docs/architecture/APPLE_INTEROP.md"
)

for f in "${REQUIRED_FILES[@]}"; do
    if [[ ! -f "$f" ]]; then
        echo "[FAIL] Missing required iPhone Mirror file: $f"
        FAIL=1
    fi
done
(( FAIL )) || echo "  [PASS] all required iPhone Mirror source and overlay files exist"

if diff -ru "$SRC_ROOT/iphone_mirror" "$OVERLAY_ROOT/iphone_mirror" >/dev/null \
    && diff -ru "$SRC_ROOT/licenses" "$OVERLAY_ROOT/licenses" >/dev/null \
    && cmp -s "$SRC_ROOT/LICENSE" "$OVERLAY_ROOT/LICENSE"; then
    echo "  [PASS] overlay iPhone Mirror runtime matches tools/iphone-mirror source"
else
    echo "[FAIL] overlay iPhone Mirror runtime has drifted from tools/iphone-mirror"
    FAIL=1
fi

if [[ -x "$CLI_BIN" ]] && grep -q '\["/usr/local/bin/neos-iphone-mirror"\]="0:0:755"' "$PROFILEDEF"; then
    echo "  [PASS] neos-iphone-mirror executable and profiledef.sh permission entry verified"
else
    echo "[FAIL] neos-iphone-mirror missing executable bit or profiledef.sh 0:0:755 entry"
    FAIL=1
fi

for pkg in pyside6 python-av python-cryptography python-numpy python-zeroconf; do
    if ! grep -qx "$pkg" "$PACKAGES"; then
        echo "[FAIL] missing iPhone Mirror package '$pkg' in $PACKAGES"
        FAIL=1
    fi
done
(( FAIL )) || echo "  [PASS] all iPhone Mirror Arch packages listed in $PACKAGES"

if grep -q '0xCodez/iphone-mirror-windows' README.md \
    && grep -q '0xCodez/iphone-mirror-windows/pull/5' README.md \
    && grep -q '0xCodez/iphone-mirror-windows/pull/3' README.md \
    && grep -q 'b24066f' README.md; then
    echo "  [PASS] README.md references upstream repo and applied GitHub fixes"
else
    echo "[FAIL] README.md missing upstream or GitHub fix references"
    FAIL=1
fi

HELP_OUT="$(NEOS_IPHONE_MIRROR_HOME="$PWD/$OVERLAY_ROOT" bash "$CLI_BIN" --help)"
STATUS_OUT="$(NEOS_IPHONE_MIRROR_HOME="$PWD/$OVERLAY_ROOT" bash "$CLI_BIN" --status)"
if [[ "$HELP_OUT" == *"Usage: neos-iphone-mirror"* ]] && [[ "$STATUS_OUT" == *"Package: present"* ]]; then
    echo "  [PASS] neos-iphone-mirror --help and --status work"
else
    echo "[FAIL] neos-iphone-mirror CLI output check failed"
    FAIL=1
fi

# Run upstream FairPlay cryptographic test vectors (21/21)
if PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$PWD/$SRC_ROOT" python3 -B "$SRC_ROOT/tests/test_fairplay.py" >/dev/null; then
    echo "  [PASS] FairPlay cryptographic test vectors passed (21/21)"
else
    echo "[FAIL] FairPlay cryptographic test vectors failed"
    FAIL=1
fi

# Verify syntax across all Python files and unit-test applied GitHub & Linux fixes
PYTHONDONTWRITEBYTECODE=1 python3 -B - <<'PY'
import ast
import pathlib
import sys

for root in (pathlib.Path("tools/iphone-mirror"), pathlib.Path("profile/airootfs/usr/share/neos/iphone-mirror")):
    for path in sorted(root.rglob("*.py")):
        ast.parse(path.read_text(encoding="utf-8"), filename=str(path))

overlay = pathlib.Path("profile/airootfs/usr/share/neos/iphone-mirror/iphone_mirror")
airplay_src = (overlay / "airplay.py").read_text(encoding="utf-8")
main_src = (overlay / "__main__.py").read_text(encoding="utf-8")
audio_src = (overlay / "audio.py").read_text(encoding="utf-8")
video_src = (overlay / "video.py").read_text(encoding="utf-8")
ui_src = (overlay / "ui.py").read_text(encoding="utf-8")

# PR #5 (neomafo88): Python 3.14+/3.15 ThreadPoolExecutor fix & .dSYM IPA stripping
assert "concurrent.futures.ThreadPoolExecutor = ThreadPoolExecutor" in airplay_src
sys.path.insert(0, str(overlay.parent.resolve()))
from iphone_mirror.control.usb import _ipa_member
assert _ipa_member("WebDriverAgentRunner-Runner.app/Info.plist") is True
assert _ipa_member("WebDriverAgentRunner-Runner.app/WebDriverAgentRunner.xctest.dSYM/Contents/Info.plist") is False

# PR #3 (botnick): --debug flag & redacted SETUP plist helper
assert "--debug" in main_src
assert "def _describe_plist(" in airplay_src
# Execute _describe_plist directly via AST-extracted function to avoid importing PySide6/av on minimal hosts
mod_ast = ast.parse(airplay_src)
fn_node = next(n for n in mod_ast.body if isinstance(n, ast.FunctionDef) and n.name == "_describe_plist")
ns = {}
exec(compile(ast.Module(body=[fn_node], type_ignores=[]), "<_describe_plist>", "exec"), ns)
described = ns["_describe_plist"]({"ekey": b"\x01" * 72, "name": "iPhone", "streams": [{"type": 110}]})
assert described["ekey"] == "<72 bytes>", described
assert described["name"] == "iPhone"

# Jitter buffer fix (kshyapk66-collab@b24066f) + Linux PipeWire/PulseAudio fallback
assert "PREBUFFER = int(RATE * 0.15)" in audio_src
assert "MAX_BUFFER = int(RATE * 0.60)" in audio_src
assert "pw-play" in audio_src and "pacat" in audio_src

# iOS 27 / UxPlay #535 short/empty codec config guard
assert "if len(payload) < 11:" in video_src

# NeOS Linux UI fixes: no unguarded os.startfile, win32-gated VK_* fallback
assert 'hasattr(os, "startfile")' in ui_src
assert 'sys.platform == "win32"' in ui_src

# Linux XDG config path
from iphone_mirror import config
if sys.platform != "win32":
    assert "neos-iphone-mirror" in str(config.APP_DIR)

print("  [PASS] syntax and all applied GitHub/Linux fix assertions passed")
PY

if (( FAIL )); then
    echo "[FAIL] iPhone Mirror verification failed."
    exit 1
fi
echo "[PASS] iPhone Mirror integration verified."
