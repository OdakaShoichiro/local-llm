#!/bin/zsh
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
source "$REPO_ROOT/scripts/lib/mise-env.zsh"

RUNTIME_ROOT="${LOCAL_GEN_AI_ROOT:-$REPO_ROOT/../local-generative-ai-runtime}"
COMFYUI_DIR="${COMFYUI_DIR:-$RUNTIME_ROOT/ComfyUI}"
VENV_DIR="${COMFYUI_VENV:-$RUNTIME_ROOT/.venv}"

section() {
  print "\n== $1 =="
}

print_value() {
  printf '%-28s %s\n' "$1" "$2"
}

section "host"
print_value "checked_at" "$(date '+%Y-%m-%d %H:%M:%S %z')"
if command -v sw_vers >/dev/null 2>&1; then
  print_value "macOS" "$(sw_vers -productVersion) ($(sw_vers -buildVersion))"
else
  print_value "macOS" "not detected"
fi
if command -v system_profiler >/dev/null 2>&1; then
  while IFS= read -r line; do
    print_value "hardware" "$line"
  done < <(system_profiler SPHardwareDataType 2>/dev/null | awk -F': *' '/Model Name:|Chip:|Memory:/ {print $1 ": " $2}')
fi

section "storage"
free_kib="$(df -Pk "$REPO_ROOT" | awk 'NR==2 {print $4}')"
free_gib="$(awk -v kib="$free_kib" 'BEGIN {printf "%.1f GiB", kib/1024/1024}')"
print_value "free_disk" "$free_gib"
if (( free_kib < 104857600 )); then
  print_value "warning" "less than 100 GiB free; do not add H3 models"
fi

section "mise / uv / paths"
print_value "mise" "$(mise --version 2>&1 | sed -n '1p')"
MANAGED_PYTHON="$(mise which python 2>/dev/null || true)"
MANAGED_UV="$(mise which uv 2>/dev/null || true)"
print_value "mise python" "${MANAGED_PYTHON:-not installed; run mise install}"
print_value "mise uv" "${MANAGED_UV:-not installed; run mise install}"
print_value "repository" "$REPO_ROOT"
print_value "runtime_root" "$RUNTIME_ROOT"
print_value "comfyui" "$COMFYUI_DIR"
print_value "comfyui output" "${COMFYUI_OUTPUT_DIR:-$COMFYUI_DIR/output}"
print_value "uv environment" "$VENV_DIR"
print_value "mise LOCAL_GEN_AI_ROOT" "${LOCAL_GEN_AI_ROOT:-unset}"
print_value "mise COMFYUI_HOST" "${COMFYUI_HOST:-unset}"
print_value "mise COMFYUI_PORT" "${COMFYUI_PORT:-unset}"
print_value "MPS fallback" "${PYTORCH_ENABLE_MPS_FALLBACK:-unset}"
print_value "HF Xet disabled" "${HF_HUB_DISABLE_XET:-unset}"

section "python / pytorch / mps"
PYTHON_CHECK="$MANAGED_PYTHON"
if [[ -x "$VENV_DIR/bin/python" ]]; then
  PYTHON_CHECK="$VENV_DIR/bin/python"
fi
if [[ -n "$PYTHON_CHECK" && -x "$PYTHON_CHECK" ]]; then
  print_value "active python" "$($PYTHON_CHECK --version 2>&1) ($PYTHON_CHECK)"
  "$PYTHON_CHECK" - <<'PY'
try:
    import torch
except Exception as exc:
    print(f"torch: unavailable ({type(exc).__name__}: {exc})")
else:
    print(f"torch: {torch.__version__}")
    print(f"mps_built: {torch.backends.mps.is_built()}")
    print(f"mps_available: {torch.backends.mps.is_available()}")
PY
else
  print_value "active python" "not installed; run ./scripts/setup.sh"
fi

section "comfyui"
if [[ -d "$COMFYUI_DIR/.git" ]]; then
  print_value "commit" "$(git -C "$COMFYUI_DIR" rev-parse --short HEAD)"
  print_value "branch" "$(git -C "$COMFYUI_DIR" branch --show-current)"
else
  print_value "status" "not installed at $COMFYUI_DIR"
fi

NODE_DIR="$COMFYUI_DIR/custom_nodes/ComfyUI-AppleSilicon-FP8"
if [[ -d "$NODE_DIR/.git" ]]; then
  print_value "apple fp8 commit" "$(git -C "$NODE_DIR" rev-parse --short HEAD)"
else
  print_value "apple fp8" "not installed"
fi

section "required h3 models"
typeset -a MODEL_PATHS
MODEL_PATHS=(
  "$COMFYUI_DIR/models/diffusion_models/minimax_h3_fl2va_pruned_int8_convrot.safetensors"
  "$COMFYUI_DIR/models/text_encoders/qwen3vl_32b_minimax_h3_nvfp4_awq.safetensors"
  "$COMFYUI_DIR/models/vae/minimax_h3_video_vae_fp16.safetensors"
  "$COMFYUI_DIR/models/vae/minimax_h3_audio_vae_fp32.safetensors"
)
for model_path in "$MODEL_PATHS[@]"; do
  if [[ -f "$model_path" ]]; then
    print_value "present" "$model_path ($(du -h "$model_path" | awk '{print $1}'))"
  else
    print_value "missing" "$model_path"
  fi
done

section "configured image model"
IMAGE_MODEL_FILE="${SD15_MODEL_FILE:-v1-5-pruned-emaonly-fp16.safetensors}"
IMAGE_MODEL_PATH="$COMFYUI_DIR/models/checkpoints/$IMAGE_MODEL_FILE"
if [[ -f "$IMAGE_MODEL_PATH" ]]; then
  print_value "present" "$IMAGE_MODEL_PATH ($(du -h "$IMAGE_MODEL_PATH" | awk '{print $1}'))"
else
  print_value "missing" "$IMAGE_MODEL_PATH"
fi

section "ollama"
if command -v ollama >/dev/null 2>&1; then
  print_value "version" "$(ollama --version 2>&1)"
  print "$(ollama ps 2>&1 || true)"
else
  print_value "status" "ollama command not found"
fi

section "toolchain"
for tool in git ffmpeg xcode-select; do
  if command -v "$tool" >/dev/null 2>&1; then
    print_value "$tool" "$(command -v "$tool")"
  else
    print_value "$tool" "not found"
  fi
done
if [[ -x "$VENV_DIR/bin/ninja" ]]; then
  print_value "ninja (uv env)" "$VENV_DIR/bin/ninja"
elif command -v ninja >/dev/null 2>&1; then
  print_value "ninja" "$(command -v ninja)"
else
  print_value "ninja" "not found"
fi
print_value "hf cli" "provided on demand by mise uv run; no global install"
