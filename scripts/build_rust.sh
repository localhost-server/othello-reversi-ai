#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR/rust_engine"

if command -v bro-boost >/dev/null 2>&1; then
  bro-boost cargo test --release
  bro-boost cargo build --release
  bro-boost cargo build --release --target aarch64-linux-android
else
  cargo test --release
  cargo build --release
  cargo build --release --target aarch64-linux-android
fi

ANDROID_SO="$ROOT_DIR/rust_engine/target/aarch64-linux-android/release/libothello_engine.so"
NEEDED="$(readelf -d "$ANDROID_SO" | grep NEEDED || true)"
echo "Android .so NEEDED:"
echo "$NEEDED"

if echo "$NEEDED" | grep -q "libc\.so\.6"; then
  echo "ERROR: $ANDROID_SO links against glibc (libc.so.6) instead of Android Bionic (libc.so)!" >&2
  exit 1
fi
if ! echo "$NEEDED" | grep -q "\[libc\.so\]"; then
  echo "ERROR: $ANDROID_SO is missing Android Bionic [libc.so] dependency!" >&2
  exit 1
fi

mkdir -p "$ROOT_DIR/app/android/app/src/main/jniLibs/arm64-v8a"
cp "$ANDROID_SO" \
   "$ROOT_DIR/app/android/app/src/main/jniLibs/arm64-v8a/libothello_engine.so"

echo "Built and synced verified Android Bionic aarch64-linux-android libothello_engine.so"
