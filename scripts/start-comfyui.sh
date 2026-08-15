#!/bin/zsh
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
source "$REPO_ROOT/scripts/lib/mise-env.zsh"

RUNTIME_ROOT="${LOCAL_GEN_AI_ROOT:-$REPO_ROOT/../local-generative-ai-runtime}"
COMFYUI_DIR="${COMFYUI_DIR:-$RUNTIME_ROOT/ComfyUI}"
VENV_DIR="${COMFYUI_VENV:-$RUNTIME_ROOT/.venv}"
COMFYUI_HOST="${COMFYUI_HOST:-127.0.0.1}"
COMFYUI_PORT="${COMFYUI_PORT:-8188}"
COMFYUI_LOG_FILE="${COMFYUI_LOG_FILE:-}"
COMFYUI_OUTPUT_DIR="${COMFYUI_OUTPUT_DIR:-}"

fail() {
  print -u2 "error: $1"
  exit 1
}

[[ -x "$VENV_DIR/bin/python" ]] || fail "uv-managed Python environment not found at $VENV_DIR; run setup.sh"
[[ -f "$COMFYUI_DIR/main.py" ]] || fail "ComfyUI main.py not found at $COMFYUI_DIR"

if [[ "$COMFYUI_HOST" != "127.0.0.1" && "${ALLOW_LAN:-0}" != "1" ]]; then
  fail "non-local binding requires ALLOW_LAN=1; default is 127.0.0.1"
fi

export PYTORCH_ENABLE_MPS_FALLBACK="${PYTORCH_ENABLE_MPS_FALLBACK:-1}"

typeset -a ARGS
ARGS=(--listen "$COMFYUI_HOST" --port "$COMFYUI_PORT")
if [[ -n "$COMFYUI_OUTPUT_DIR" ]]; then
  mkdir -p "$COMFYUI_OUTPUT_DIR/pictures" "$COMFYUI_OUTPUT_DIR/videos"
  ARGS+=(--output-directory "$COMFYUI_OUTPUT_DIR")
  print "Output directory: $COMFYUI_OUTPUT_DIR"
fi
if [[ -n "${COMFYUI_EXTRA_ARGS:-}" ]]; then
  ARGS+=( ${(z)COMFYUI_EXTRA_ARGS} )
fi

print "Starting ComfyUI at http://$COMFYUI_HOST:$COMFYUI_PORT"
print "Python: $($VENV_DIR/bin/python --version 2>&1)"
print "PYTORCH_ENABLE_MPS_FALLBACK=$PYTORCH_ENABLE_MPS_FALLBACK"
print "ASFP8_* overrides are not set by this launcher"
if [[ -n "$COMFYUI_LOG_FILE" ]]; then
  mkdir -p "${COMFYUI_LOG_FILE:h}"
  print "Log file: $COMFYUI_LOG_FILE"
  set +e
  "$VENV_DIR/bin/python" "$COMFYUI_DIR/main.py" "${ARGS[@]}" 2>&1 | tee -a "$COMFYUI_LOG_FILE"
  pipeline_status=("${pipestatus[@]}")
  set -e
  exit "${pipeline_status[1]:-1}"
fi
exec "$VENV_DIR/bin/python" "$COMFYUI_DIR/main.py" "${ARGS[@]}"
