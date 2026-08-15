#!/bin/zsh
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
source "$REPO_ROOT/scripts/lib/mise-env.zsh"

RUNTIME_ROOT="${LOCAL_GEN_AI_ROOT:-$REPO_ROOT/../local-generative-ai-runtime}"
COMFYUI_DIR="${COMFYUI_DIR:-$RUNTIME_ROOT/ComfyUI}"
HF_REPO="${SD15_HF_REPO:-Comfy-Org/stable-diffusion-v1-5-archive}"
MODEL_FILE="${SD15_MODEL_FILE:-v1-5-pruned-emaonly-fp16.safetensors}"
STAGE_DIR="${RUNTIME_ROOT}/.downloads/sd15"
TARGET_DIR="$COMFYUI_DIR/models/checkpoints"
TARGET_FILE="$TARGET_DIR/$MODEL_FILE"
STAGE_FILE="$STAGE_DIR/$MODEL_FILE"
PYTHON_BIN="$(mise which python 2>/dev/null || true)"
UV_BIN="$(mise which uv 2>/dev/null || true)"

fail() {
  print -u2 "error: $1"
  exit 1
}

[[ -n "$PYTHON_BIN" && -x "$PYTHON_BIN" ]] || fail "mise Python is not installed; run ./scripts/setup.sh"
[[ -n "$UV_BIN" && -x "$UV_BIN" ]] || fail "mise uv is not installed; run ./scripts/setup.sh"
[[ -d "$COMFYUI_DIR" ]] || fail "ComfyUI directory not found at $COMFYUI_DIR; run setup.sh first"

free_kib="$(df -Pk "$REPO_ROOT" | awk 'NR==2 {print $4}')"
if (( free_kib < 104857600 && "${ALLOW_LOW_DISK:-0}" != "1" )); then
  fail "less than 100 GiB is free; refusing to download an image model (set ALLOW_LOW_DISK=1 only after review)"
fi
if (( free_kib < 104857600 )); then
  print "warning: less than 100 GiB is free; continuing because ALLOW_LOW_DISK=1"
fi

if [[ -s "$TARGET_FILE" ]]; then
  print "Already present: $TARGET_FILE"
  exit 0
fi

mkdir -p "$STAGE_DIR" "$TARGET_DIR"
print "Downloading $MODEL_FILE from $HF_REPO"
print "The model is downloaded explicitly through mise Python + uv's isolated Hugging Face CLI."
"$UV_BIN" run --isolated --python "$PYTHON_BIN" --with huggingface_hub hf download \
  "$HF_REPO" "$MODEL_FILE" --local-dir "$STAGE_DIR"

[[ -s "$STAGE_FILE" ]] || fail "download did not produce $STAGE_FILE"
mv "$STAGE_FILE" "$TARGET_FILE"
print "Installed: $TARGET_FILE ($(du -h "$TARGET_FILE" | awk '{print $1}'))"
print "Restart ComfyUI before using the new checkpoint: ./scripts/stop-comfyui.sh && ./scripts/start-comfyui.sh"
