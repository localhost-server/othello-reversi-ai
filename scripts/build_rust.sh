#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR/rust_engine"

if command -v bro-boost >/dev/null 2>&1; then
  bro-boost cargo test --release
  bro-boost cargo build --release
else
  cargo test --release
  cargo build --release
fi

mkdir -p "$ROOT_DIR/app/android/app/src/main/jniLibs/arm64-v8a"
cp "$ROOT_DIR/rust_engine/target/release/libothello_engine.so" \
   "$ROOT_DIR/app/android/app/src/main/jniLibs/arm64-v8a/libothello_engine.so"

echo "Built and synced libothello_engine.so"
