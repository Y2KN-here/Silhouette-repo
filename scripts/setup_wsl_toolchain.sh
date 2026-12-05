#!/usr/bin/env bash
set -euo pipefail

# Sets up Theos + iOS 9.3/10.3 SDKs + Linux ARMv7 cross-toolchain inside WSL2 Ubuntu.
if [ "${EUID}" -eq 0 ]; then
    echo "ERROR: Run setup_wsl_toolchain.sh as a normal user (e.g. dev), not root."
    exit 1
fi

THEOS_DIR="${THEOS:-$HOME/theos}"

echo "[1/5] Installing Ubuntu build dependencies..."
sudo apt-get update
sudo apt-get install -y \
    git build-essential clang llvm cmake ninja-build curl unzip xz-utils \
    dpkg-dev bzip2 gzip python3 perl rsync libtinfo6 fakeroot

echo "[2/5] Installing Theos + Linux iOS toolchain (non-Swift C/ObjC)..."
if [ ! -d "$THEOS_DIR" ] || [ ! -x "$THEOS_DIR/toolchain/linux/iphone/bin/clang" ]; then
    export CI=1
    export THEOS="$THEOS_DIR"
    bash -c "$(curl -fsSL https://raw.githubusercontent.com/theos/theos/master/bin/install-theos)"
fi

echo "[3/5] Installing iPhoneOS9.3.sdk and iPhoneOS10.3.sdk (for ARMv7 support)..."
mkdir -p "$THEOS_DIR/sdks"
if [ ! -d "$THEOS_DIR/sdks/iPhoneOS9.3.sdk" ] || [ ! -d "$THEOS_DIR/sdks/iPhoneOS10.3.sdk" ]; then
    TMP_SDKS="/tmp/theos-sdks"
    rm -rf "$TMP_SDKS"
    git clone --depth 1 https://github.com/theos/sdks.git "$TMP_SDKS"
    for sdk in iPhoneOS9.3.sdk iPhoneOS10.3.sdk; do
        if [ -d "$TMP_SDKS/$sdk" ]; then
            rm -rf "$THEOS_DIR/sdks/$sdk"
            cp -R "$TMP_SDKS/$sdk" "$THEOS_DIR/sdks/"
        fi
    done
    rm -rf "$TMP_SDKS"
fi

echo "[3b/5] Patching iPhoneOS9.3.sdk missing C/launch TBD stubs..."
if [ -f "$THEOS_DIR/sdks/iPhoneOS10.3.sdk/usr/lib/system/liblaunch.tbd" ] && \
   [ ! -f "$THEOS_DIR/sdks/iPhoneOS9.3.sdk/usr/lib/system/liblaunch.tbd" ]; then
    cp "$THEOS_DIR/sdks/iPhoneOS10.3.sdk/usr/lib/system/liblaunch.tbd" \
       "$THEOS_DIR/sdks/iPhoneOS9.3.sdk/usr/lib/system/liblaunch.tbd"
fi
python3 - "$THEOS_DIR/sdks/iPhoneOS9.3.sdk/usr/lib/system/libsystem_c.tbd" <<'PYEOF'
import sys
path = sys.argv[1]
text = open(path, "r", encoding="utf-8").read()
if "_memset," not in text and "_memmem, _memset_s" in text:
    text = text.replace(
        "_memmem, _memset_s",
        "_memccpy, _memchr, _memcmp, _memcpy, _memmem, _memmove, _memset, _memset_s, _strchr, _strcmp, _strncmp, _strnlen",
        1,
    )
    open(path, "w", encoding="utf-8").write(text)
    print("Patched libsystem_c.tbd in iPhoneOS9.3.sdk")
PYEOF

echo "[4/5] Verifying toolchain & SDKs..."
ls -d "$THEOS_DIR/sdks/"iPhoneOS*.sdk
"$THEOS_DIR/toolchain/linux/iphone/bin/clang" --version || true

echo "[5/5] Toolchain setup complete (THEOS=$THEOS_DIR)."
