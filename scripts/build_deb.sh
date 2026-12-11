#!/usr/bin/env bash
set -euo pipefail
umask 022

# Builds and verifies the standalone Silhouette .deb for iOS 6.1.3+ / ARMv7.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

export THEOS="${THEOS:-$HOME/theos}"
SDK_VERSION="${SDK_VERSION:-9.3}"

# Note: Building on /mnt/c can hit WSL 0777 NTFS permissions on DEBIAN scripts/dirs.
# Mirror to a native Linux staging path with clean POSIX permissions if running from /mnt/.
WORK_DIR="$ROOT_DIR"
if [[ "$ROOT_DIR" == /mnt/* ]]; then
    WORK_DIR="/tmp/silhouette-build"
    echo "Mirroring source from $ROOT_DIR to native WSL path $WORK_DIR..."
    rm -rf "$WORK_DIR"
    mkdir -p "$WORK_DIR"
    rsync -rlptD --no-perms --chmod=D0755,F0644 --exclude='.theos' --exclude='packages' --exclude='build' "$ROOT_DIR/" "$WORK_DIR/"
fi

cd "$WORK_DIR"
chmod 0755 layout layout/DEBIAN layout/DEBIAN/postinst layout/DEBIAN/postrm

make clean
make package FINALPACKAGE=1 SDK_VERSION="$SDK_VERSION"

LATEST_DEB="$(ls -1t packages/*.deb | head -n 1)"
echo "Built package: $LATEST_DEB"

if [[ "$WORK_DIR" != "$ROOT_DIR" ]]; then
    mkdir -p "$ROOT_DIR/packages"
    cp "$LATEST_DEB" "$ROOT_DIR/packages/"
    LATEST_DEB="$ROOT_DIR/packages/$(basename "$LATEST_DEB")"
fi

echo "=== Package Control Metadata ==="
dpkg-deb -I "$LATEST_DEB"

echo "=== Package Contents ==="
dpkg-deb -c "$LATEST_DEB"

echo "=== Verifying Standalone App Constraints ==="
if dpkg-deb -c "$LATEST_DEB" | grep -q "MobileSubstrate"; then
    echo "ERROR: Unexpected MobileSubstrate path found in standalone app package!"
    exit 1
fi
dpkg-deb -c "$LATEST_DEB" | grep -q "Applications/SilhouetteClassic.app/SilhouetteClassic"

echo "Verification passed: standalone /Applications/SilhouetteClassic.app .deb ready."
