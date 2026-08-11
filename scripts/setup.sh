#!/bin/zsh
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"

fail() {
  print -u2 "error: $1"
  exit 1
}

command -v mise >/dev/null 2>&1 || fail "mise is required"
print "Installing project tools from mise.toml (Python + uv)"
mise install -C "$REPO_ROOT" --locked python uv
source "$REPO_ROOT/scripts/lib/mise-env.zsh"

RUNTIME_ROOT="${LOCAL_GEN_AI_ROOT:-$REPO_ROOT/../local-generative-ai-runtime}"
COMFYUI_DIR="${COMFYUI_DIR:-$RUNTIME_ROOT/ComfyUI}"
VENV_DIR="${COMFYUI_VENV:-$RUNTIME_ROOT/.venv}"
COMFYUI_REPO="${COMFYUI_REPO:-https://github.com/Comfy-Org/ComfyUI.git}"
APPLE_FP8_REPO="${APPLE_FP8_REPO:-https://github.com/pawel-mazurkiewicz/ComfyUI-AppleSilicon-FP8.git}"
PYTHON_BIN="$(mise which python)"
UV_BIN="$(mise which uv)"

python_version="$($PYTHON_BIN -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}.{sys.version_info.micro}")')"
print "mise Python: $python_version"
print "mise uv: $($UV_BIN --version)"

mkdir -p "$RUNTIME_ROOT"

if [[ ! -e "$COMFYUI_DIR" ]]; then
  print "Cloning ComfyUI into $COMFYUI_DIR"
  git clone "$COMFYUI_REPO" "$COMFYUI_DIR"
elif [[ ! -d "$COMFYUI_DIR/.git" ]]; then
  fail "$COMFYUI_DIR exists but is not a Git checkout; choose another COMFYUI_DIR"
else
  print "Keeping existing ComfyUI checkout at $COMFYUI_DIR; no pull or reset performed"
fi

if [[ ! -e "$VENV_DIR" ]]; then
  print "Creating uv-managed environment at $VENV_DIR"
  "$UV_BIN" venv --python "$PYTHON_BIN" "$VENV_DIR"
elif [[ ! -f "$VENV_DIR/pyvenv.cfg" || ! -x "$VENV_DIR/bin/python" ]]; then
  fail "$VENV_DIR exists but does not contain a usable Python environment"
else
  print "Keeping existing Python environment at $VENV_DIR"
fi

VENV_PYTHON="$VENV_DIR/bin/python"
print "Installing ComfyUI dependencies with uv"
"$UV_BIN" pip install --python "$VENV_PYTHON" -r "$COMFYUI_DIR/requirements.txt"

NODE_DIR="$COMFYUI_DIR/custom_nodes/ComfyUI-AppleSilicon-FP8"
mkdir -p "$COMFYUI_DIR/custom_nodes"
if [[ ! -e "$NODE_DIR" ]]; then
  print "Cloning Apple Silicon FP8 compatibility node into $NODE_DIR"
  git clone "$APPLE_FP8_REPO" "$NODE_DIR"
elif [[ ! -d "$NODE_DIR/.git" ]]; then
  fail "$NODE_DIR exists but is not a Git checkout; inspect it before continuing"
else
  print "Keeping existing Apple Silicon FP8 checkout; no pull or reset performed"
fi

if [[ -f "$NODE_DIR/requirements.txt" ]]; then
  print "Installing Apple Silicon custom-node dependencies with uv"
  "$UV_BIN" pip install --python "$VENV_PYTHON" -r "$NODE_DIR/requirements.txt"
fi

"$UV_BIN" pip check --python "$VENV_PYTHON"

print ""
print "Setup completed without downloading model weights."
print "ComfyUI commit: $(git -C "$COMFYUI_DIR" rev-parse --short HEAD)"
print "Python environment: $($VENV_PYTHON --version 2>&1)"
print "Next: run ./scripts/check-env.sh, then explicitly run ./scripts/download-models.sh"
