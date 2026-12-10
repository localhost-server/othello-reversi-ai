#!/usr/bin/env bash
exec /usr/bin/qemu-x86_64 -L /usr/x86_64-linux-gnu "$(dirname "$0")/aapt2-x64" "$@"
