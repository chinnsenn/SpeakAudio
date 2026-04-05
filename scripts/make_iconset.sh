#!/bin/bash

# [INPUT]: AppResources/icon_base.png (1024x1024)
# [OUTPUT]: AppResources/AppIcon.iconset/
# [POS]: 图标构建流水线的核心工具
# [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md

set -e

BASE_IMAGE="AppResources/icon_base.png"
ICONSET_DIR="AppResources/AppIcon.iconset"

if [ ! -f "$BASE_IMAGE" ]; then
    echo "Error: $BASE_IMAGE not found."
    exit 1
fi

mkdir -p "$ICONSET_DIR"

# 定义需要的尺寸
# 格式: size filename
declare -a sizes=(
    "16 icon_16x16.png"
    "32 icon_16x16@2x.png"
    "32 icon_32x32.png"
    "64 icon_32x32@2x.png"
    "128 icon_128x128.png"
    "256 icon_128x128@2x.png"
    "256 icon_256x256.png"
    "512 icon_256x256@2x.png"
    "512 icon_512x512.png"
    "1024 icon_512x512@2x.png"
)

echo "Generating iconset from $BASE_IMAGE..."

for item in "${sizes[@]}"; do
    size=$(echo $item | cut -d' ' -f1)
    name=$(echo $item | cut -d' ' -f2)
    sips -z "$size" "$size" "$BASE_IMAGE" --out "$ICONSET_DIR/$name" > /dev/null
done

echo "Done. Iconset created at $ICONSET_DIR"
