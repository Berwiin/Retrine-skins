#!/bin/bash
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
SRC="$HERE/../../tweak/Sources"
RUST="$HERE/../../vendor/clover-wgsl"
OUT="$HERE/build"
mkdir -p "$OUT"
pushd "$RUST" >/dev/null
cargo build --locked --target-dir build/target
popd >/dev/null
xcrun --sdk macosx clang -arch "$(uname -m)" -fobjc-arc -I"$HERE" -I"$SRC" -I"$RUST/include" \
    -framework Foundation -framework Metal -lz "$HERE/draft.m" "$SRC/Shared/ShaderPort/Draft.m" \
    "$RUST/build/target/debug/libclover_wgsl.a" -o "$OUT/clover-draft"
python3 - "$OUT/draft.zip" <<'PY'
import sys, zipfile
with zipfile.ZipFile(sys.argv[1], 'w', compression=zipfile.ZIP_DEFLATED) as draft:
    draft.writestr('manifest.json', '{"contract":1,"name":"Gradient","kind":"player","uses":["layout"]}')
    draft.writestr('shader.wgsl', 'fn demo(uv:vec2f)->vec4f {return vec4f(demoUV(uv), frame.time, 1.);}')
PY
"$OUT/clover-draft" "$OUT/draft.zip"
