#!/bin/sh
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
SRC=$(cd "$HERE/../../tweak/Sources" && pwd)
OUT=$(mktemp -d "${TMPDIR:-/tmp}/retrine-custom-video.XXXXXX")
trap 'rm -rf "$OUT"' EXIT
SDK=$(xcrun --sdk macosx --show-sdk-path)
xcrun clang -target "$(uname -m)-apple-ios17.0-macabi" -isysroot "$SDK" \
    -iframework "$SDK/System/iOSSupport/System/Library/Frameworks" -I"$SRC" -fobjc-arc -Wall \
    "$HERE/check.m" "$SRC/Shared/CustomVideo/CustomVideoStore.m" "$SRC/Shared/CustomVideo/CustomVideoPlayback.m" \
    "$SRC/Shared/CustomVideo/CustomVideo.m" "$SRC/Core/SGLocalize.m" -framework PhotosUI -framework QuartzCore \
    "$SRC/Shared/LocalFiles/LocalFiles.m" "$SRC/Shared/AnimatedArtwork/SGCoverMedia.m" \
    -framework Foundation -framework UIKit -framework CoreGraphics -framework ImageIO -framework UniformTypeIdentifiers \
    -framework AVFoundation -framework CoreMedia -framework CoreVideo -o "$OUT/custom-video"
"$OUT/custom-video" "$OUT"
