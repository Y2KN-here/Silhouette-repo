#!/usr/bin/env bash
set -euo pipefail

# Copies a built .deb into cydia-repo/debs/ and regenerates Packages, Packages.bz2, Packages.gz.
# Previous .deb versions in cydia-repo/debs/ are preserved by default for versioned Cydia updates.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
REPO_DIR="$ROOT_DIR/cydia-repo"
DEBS_DIR="$REPO_DIR/debs"

DEB_PATH="${1:-}"
if [ -z "$DEB_PATH" ]; then
    DEB_PATH="$(ls -1t "$ROOT_DIR"/packages/*.deb 2>/dev/null | head -n 1 || true)"
fi

if [ -z "$DEB_PATH" ] || [ ! -f "$DEB_PATH" ]; then
    echo "ERROR: No .deb found. Pass path as first argument or build with scripts/build_deb.sh first."
    exit 1
fi

mkdir -p "$DEBS_DIR"
cp "$DEB_PATH" "$DEBS_DIR/"

cd "$REPO_DIR"
echo "Scanning packages in $DEBS_DIR..."
dpkg-scanpackages -m ./debs > Packages
bzip2 -kf Packages
gzip -kf Packages

echo "Updated Cydia repo index:"
ls -lh "$REPO_DIR/Packages" "$REPO_DIR/Packages.bz2" "$REPO_DIR/Packages.gz" "$REPO_DIR/Release"
