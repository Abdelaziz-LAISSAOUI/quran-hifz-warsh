#!/usr/bin/env bash
# Download the tajweed-v2 model + its code, the Warsh text, and build the Python env (nothing here is committed).
set -euo pipefail
cd "$(dirname "$0")"
HF=https://huggingface.co/Hisnlabs/tajweed-v2/resolve/main
mkdir -p vendor/onnx text recordings
for f in config.json imam.py inference.py warsh.py modeling.py README.md onnx/model-int8.onnx; do
  [ -s "vendor/$f" ] || curl -fL --progress-bar -o "vendor/$f" "$HF/$f"
done
[ -s text/ara-quranwarsh.json ] || curl -fL -o text/ara-quranwarsh.json \
  https://cdn.jsdelivr.net/gh/fawazahmed0/quran-api@1/editions/ara-quranwarsh.json
[ -x .venv/bin/python ] || uv venv -q --python 3.12 .venv
uv pip install -q --python .venv/bin/python onnxruntime numpy faster-whisper quran-transcript levenshtein
mkdir -p ../../app/assets/models && cp vendor/onnx/model-int8.onnx ../../app/assets/models/tajweed-v2-int8.onnx
echo "ready: .venv/bin/python record.py --list"
