#!/bin/zsh
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
source "$REPO_ROOT/scripts/lib/mise-env.zsh"

RUNTIME_ROOT="${LOCAL_GEN_AI_ROOT:-$REPO_ROOT/../local-generative-ai-runtime}"
COMFYUI_DIR="${COMFYUI_DIR:-$RUNTIME_ROOT/ComfyUI}"
VENV_DIR="${COMFYUI_VENV:-$RUNTIME_ROOT/.venv}"
COMFYUI_HOST="${COMFYUI_HOST:-127.0.0.1}"
COMFYUI_PORT="${COMFYUI_PORT:-8188}"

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
if [[ -n "${COMFYUI_EXTRA_ARGS:-}" ]]; then
  ARGS+=( ${(z)COMFYUI_EXTRA_ARGS} )
fi

print "Starting ComfyUI at http://$COMFYUI_HOST:$COMFYUI_PORT"
print "Python: $($VENV_DIR/bin/python --version 2>&1)"
print "PYTORCH_ENABLE_MPS_FALLBACK=$PYTORCH_ENABLE_MPS_FALLBACK"
print "ASFP8_* overrides are not set by this launcher"
exec "$VENV_DIR/bin/python" "$COMFYUI_DIR/main.py" "${ARGS[@]}"

