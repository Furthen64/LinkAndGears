#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CC_BIN="${CC:-cc}"
RUST_MANIFEST="${RUST_MANIFEST:-$SCRIPT_DIR/native/rust/Cargo.toml}"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

command -v "$CC_BIN" >/dev/null 2>&1 || {
  echo "C compiler not found: $CC_BIN" >&2
  exit 1
}
command -v cargo >/dev/null 2>&1 || {
  echo "cargo is not installed" >&2
  exit 1
}

"$CC_BIN" \
  -std=c11 -Wall -Wextra -Werror \
  -I"$SCRIPT_DIR/native" \
  "$SCRIPT_DIR/native/box3d_adapter.c" \
  "$SCRIPT_DIR/native/box3d_adapter_probe.c" \
  -o "$TMP_DIR/box3d_adapter_probe"

"$TMP_DIR/box3d_adapter_probe"

cargo test --manifest-path "$RUST_MANIFEST" --quiet

echo "Native adapter tests passed."
