#!/usr/bin/env bash
set -euo pipefail

# Cross-compiles libFLAC as a static ARMv7 library (libFLAC.a) for iOS 9.0+.
# Run inside WSL2 Ubuntu after scripts/setup_wsl_toolchain.sh.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

THEOS_DIR="${THEOS:-$HOME/theos}"
SDK_VERSION="${SDK_VERSION:-9.3}"
SDK_PATH="$THEOS_DIR/sdks/iPhoneOS${SDK_VERSION}.sdk"
TOOLCHAIN_BIN="$THEOS_DIR/toolchain/linux/iphone/bin"

FLAC_VERSION="${FLAC_VERSION:-1.3.4}"
FLAC_TAR="flac-${FLAC_VERSION}.tar.xz"
FLAC_URL="https://github.com/xiph/flac/releases/download/${FLAC_VERSION}/${FLAC_TAR}"

SRC_PARENT="$ROOT_DIR/third_party"
SRC_DIR="$SRC_PARENT/flac-src"
BUILD_DIR="$ROOT_DIR/build/libflac-armv7"
PREFIX_DIR="$ROOT_DIR/third_party/prebuilt/armv7"

if [ ! -d "$SDK_PATH" ]; then
    echo "ERROR: SDK not found at $SDK_PATH"
    exit 1
fi

CC_BIN="$TOOLCHAIN_BIN/clang"
AR_BIN="$(command -v "$TOOLCHAIN_BIN/llvm-ar" || command -v "$TOOLCHAIN_BIN/arm-apple-darwin11-ar" || echo "$TOOLCHAIN_BIN/ar")"
RANLIB_BIN="$(command -v "$TOOLCHAIN_BIN/llvm-ranlib" || command -v "$TOOLCHAIN_BIN/arm-apple-darwin11-ranlib" || echo "$TOOLCHAIN_BIN/ranlib")"

if [ ! -x "$CC_BIN" ]; then
    echo "ERROR: Cross-compiler clang not found at $CC_BIN"
    exit 1
fi

mkdir -p "$SRC_PARENT" "$BUILD_DIR" "$PREFIX_DIR"

if [ ! -d "$SRC_DIR" ]; then
    echo "Downloading libFLAC ${FLAC_VERSION}..."
    curl -fSL "$FLAC_URL" -o "/tmp/${FLAC_TAR}"
    rm -rf "/tmp/flac-${FLAC_VERSION}"
    tar -xf "/tmp/${FLAC_TAR}" -C /tmp
    mv "/tmp/flac-${FLAC_VERSION}" "$SRC_DIR"
    rm -f "/tmp/${FLAC_TAR}"
fi

echo "Configuring libFLAC ${FLAC_VERSION} for armv7 (iOS 9.0 min)..."
cmake -S "$SRC_DIR" -B "$BUILD_DIR" \
    -DCMAKE_SYSTEM_NAME=Darwin \
    -DCMAKE_OSX_ARCHITECTURES=armv7 \
    -DCMAKE_OSX_SYSROOT="$SDK_PATH" \
    -DCMAKE_C_COMPILER="$CC_BIN" \
    -DCMAKE_CXX_COMPILER="$TOOLCHAIN_BIN/clang++" \
    -DCMAKE_AR="$AR_BIN" \
    -DCMAKE_RANLIB="$RANLIB_BIN" \
    -DCMAKE_C_FLAGS="-target armv7-apple-ios9.0 -arch armv7 -isysroot $SDK_PATH -miphoneos-version-min=9.0 -std=c99 -O3" \
    -DCMAKE_CXX_FLAGS="-target armv7-apple-ios9.0 -arch armv7 -isysroot $SDK_PATH -miphoneos-version-min=9.0 -O3" \
    -DCMAKE_INSTALL_PREFIX="$PREFIX_DIR" \
    -DBUILD_SHARED_LIBS=OFF \
    -DBUILD_CXXLIBS=OFF \
    -DWITH_OGG=OFF \
    -DBUILD_PROGRAMS=OFF \
    -DBUILD_EXAMPLES=OFF \
    -DBUILD_TESTING=OFF \
    -DBUILD_DOCS=OFF \
    -DINSTALL_MANPAGES=OFF

echo "Building and installing libFLAC.a..."
cmake --build "$BUILD_DIR" --target FLAC -j"$(nproc)"
mkdir -p "$PREFIX_DIR/lib" "$PREFIX_DIR/include"
cp "$BUILD_DIR/src/libFLAC/libFLAC.a" "$PREFIX_DIR/lib/libFLAC.a"
cp -R "$SRC_DIR/include/FLAC" "$PREFIX_DIR/include/"
"$RANLIB_BIN" "$PREFIX_DIR/lib/libFLAC.a"

echo "Verifying static archive..."
ls -lh "$PREFIX_DIR/lib/libFLAC.a"
file "$PREFIX_DIR/lib/libFLAC.a" || true
