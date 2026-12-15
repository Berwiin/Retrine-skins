#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export CARGO_TARGET_DIR="$PWD/build/target"
cargo test --locked
cargo build --locked
cc=(xcrun --sdk macosx clang -arch "$(uname -m)")
"${cc[@]}" -Iinclude tests/smoke.c "$CARGO_TARGET_DIR/debug/libclover_wgsl.a" -o build/smoke
build/smoke tests/smoke.wgsl build/smoke.metal
"${cc[@]}" -fobjc-arc -framework Foundation -framework Metal tests/compile.m -o build/compile
build/compile build/smoke.metal
