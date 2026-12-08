#!/bin/bash
# 下载 MobileCLIP s2 CoreML 模型（Apple 官方导出，apple-ascl 许可）
# 用法：scripts/fetch_models.sh [目标目录]
set -euo pipefail

DEST="${1:-CoreMLModels}"
BASE="https://huggingface.co/apple/coreml-mobileclip/resolve/main"

FILES=(
  "mobileclip_s2_image.mlpackage/Manifest.json"
  "mobileclip_s2_image.mlpackage/Data/com.apple.CoreML/model.mlmodel"
  "mobileclip_s2_image.mlpackage/Data/com.apple.CoreML/weights/weight.bin"
  "mobileclip_s2_text.mlpackage/Manifest.json"
  "mobileclip_s2_text.mlpackage/Data/com.apple.CoreML/model.mlmodel"
  "mobileclip_s2_text.mlpackage/Data/com.apple.CoreML/weights/weight.bin"
)

mkdir -p "$DEST"

for f in "${FILES[@]}"; do
  out="$DEST/$f"
  if [ -s "$out" ]; then
    echo "skip (exists): $f"
    continue
  fi
  mkdir -p "$(dirname "$out")"
  echo "download: $f"
  curl -fL --retry 5 --retry-delay 3 --retry-all-errors -o "$out.part" "$BASE/$f"
  mv "$out.part" "$out"
done

# tokenizer 资源（与 CLIP ViT-B/32 一致，hash 已核对）
if [ ! -s "$DEST/vocab.json" ]; then
  echo "download: vocab.json"
  curl -fL --retry 5 --retry-delay 3 --retry-all-errors \
    -o "$DEST/vocab.json" \
    "https://huggingface.co/openai/clip-vit-base-patch32/resolve/main/vocab.json"
fi
if [ ! -s "$DEST/merges.txt" ]; then
  echo "download: merges.txt"
  curl -fL --retry 5 --retry-delay 3 --retry-all-errors \
    -o "$DEST/merges.txt" \
    "https://huggingface.co/openai/clip-vit-base-patch32/resolve/main/merges.txt"
fi

echo "---- 校验 ----"
du -sh "$DEST"/mobileclip_s2_image.mlpackage "$DEST"/mobileclip_s2_text.mlpackage
ls -l "$DEST/vocab.json" "$DEST/merges.txt"
echo "done."
