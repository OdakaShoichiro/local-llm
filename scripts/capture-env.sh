#!/bin/zsh
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
source "$REPO_ROOT/scripts/lib/mise-env.zsh"

RUNTIME_ROOT="${LOCAL_GEN_AI_ROOT:-$REPO_ROOT/../local-generative-ai-runtime}"
VENV_DIR="${COMFYUI_VENV:-$RUNTIME_ROOT/.venv}"
UV_BIN="$(mise which uv 2>/dev/null || true)"
REPORT_DIR="${LOCAL_GEN_AI_REPORT_DIR:-$RUNTIME_ROOT/reports}"
STAMP="$(date '+%Y%m%d-%H%M%S')"
REPORT_FILE="$REPORT_DIR/environment-$STAMP.txt"
FREEZE_FILE="$REPORT_DIR/uv-pip-freeze-$STAMP.txt"

[[ -x "$VENV_DIR/bin/python" ]] || {
  print -u2 "error: uv-managed Python environment not found at $VENV_DIR; run setup.sh"
  exit 1
}
[[ -n "$UV_BIN" && -x "$UV_BIN" ]] || {
  print -u2 "error: mise uv is not installed; run setup.sh"
  exit 1
}

mkdir -p "$REPORT_DIR"
"$REPO_ROOT/scripts/check-env.sh" > "$REPORT_FILE"
{
  print "\n== comfyui status =="
  "$REPO_ROOT/scripts/status-comfyui.sh"
} >> "$REPORT_FILE"
{
  print "\n== uv pip freeze =="
  "$UV_BIN" pip freeze --python "$VENV_DIR/bin/python"
} > "$FREEZE_FILE"

print "Environment report: $REPORT_FILE"
print "uv pip freeze: $FREEZE_FILE"
