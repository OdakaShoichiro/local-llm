#!/bin/zsh
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
source "$REPO_ROOT/scripts/lib/mise-env.zsh"

RUNTIME_ROOT="${LOCAL_GEN_AI_ROOT:-$REPO_ROOT/../local-generative-ai-runtime}"
COMFYUI_DIR="${COMFYUI_DIR:-$RUNTIME_ROOT/ComfyUI}"
HF_REPO="${MINIMAX_H3_HF_REPO:-Comfy-Org/MiniMax-H3}"
STAGE_DIR="${RUNTIME_ROOT}/.downloads/minimax-h3"
PYTHON_BIN="$(mise which python 2>/dev/null || true)"
UV_BIN="$(mise which uv 2>/dev/null || true)"

fail() {
  print -u2 "error: $1"
  exit 1
}

[[ -n "$PYTHON_BIN" && -x "$PYTHON_BIN" ]] || fail "mise Python is not installed; run ./scripts/setup.sh"
[[ -n "$UV_BIN" && -x "$UV_BIN" ]] || fail "mise uv is not installed; run ./scripts/setup.sh"
[[ -d "$COMFYUI_DIR" ]] || fail "ComfyUI directory not found at $COMFYUI_DIR; run setup.sh first"

# Run the official Hugging Face CLI in an isolated uv environment, using the
# Python selected by mise. Model download tooling does not enter ComfyUI's env.
typeset -a HF_COMMAND
HF_COMMAND=("$UV_BIN" run --isolated --python "$PYTHON_BIN" --with huggingface_hub hf)

free_kib="$(df -Pk "$REPO_ROOT" | awk 'NR==2 {print $4}')"
if (( free_kib < 104857600 && "${ALLOW_LOW_DISK:-0}" != "1" )); then
  fail "less than 100 GiB is free; refusing to download H3 models (set ALLOW_LOW_DISK=1 only after review)"
fi
if (( free_kib < 104857600 )); then
  print "warning: less than 100 GiB is free; continuing because ALLOW_LOW_DISK=1"
fi

mkdir -p "$STAGE_DIR"

# source path in the official Comfy-Org/MiniMax-H3 repository | local model folder
typeset -a MODEL_SPECS
MODEL_SPECS=(
  'diffusion_models/minimax_h3_fl2va_pruned_int8_convrot.safetensors|diffusion_models'
  'text_encoders/qwen3vl_32b_minimax_h3_nvfp4_awq.safetensors|text_encoders'
  'vae/minimax_h3_video_vae_fp16.safetensors|vae'
  'vae/minimax_h3_audio_vae_fp32.safetensors|vae'
)

for spec in "$MODEL_SPECS[@]"; do
  source_path="${spec%%|*}"
  local_folder="${spec##*|}"
  filename="${source_path##*/}"
  target_dir="$COMFYUI_DIR/models/$local_folder"
  target_file="$target_dir/$filename"
  stage_file="$STAGE_DIR/$source_path"

  if [[ -s "$target_file" ]]; then
    print "Already present: $target_file"
    continue
  fi

  mkdir -p "$target_dir" "${stage_file:h}"
  if [[ -s "$stage_file" ]]; then
    print "Existing staged candidate found; Hugging Face CLI will validate or resume it"
  else
    print "Downloading $source_path from $HF_REPO"
  fi
  "${HF_COMMAND[@]}" download "$HF_REPO" "$source_path" --local-dir "$STAGE_DIR"

  [[ -s "$stage_file" ]] || fail "download did not produce $stage_file"
  mv "$stage_file" "$target_file"
  print "Installed: $target_file"
done

print ""
print "MiniMax H3 model set is present. Run ./scripts/check-env.sh before starting ComfyUI."
