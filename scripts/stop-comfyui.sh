#!/bin/zsh
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
source "$REPO_ROOT/scripts/lib/mise-env.zsh"

RUNTIME_ROOT="${LOCAL_GEN_AI_ROOT:-$REPO_ROOT/../local-generative-ai-runtime}"
COMFYUI_DIR="${COMFYUI_DIR:-$RUNTIME_ROOT/ComfyUI}"
COMFYUI_PORT="${COMFYUI_PORT:-8188}"

typeset -a PIDS
PIDS=(${(@f)$(ps -axo pid=,command= | awk -v main="$COMFYUI_DIR/main.py" -v port="$COMFYUI_PORT" 'index($0, main) && index($0, "--port " port) {print $1}')})

if (( ${#PIDS[@]} == 0 )); then
  print "No ComfyUI process matched $COMFYUI_DIR/main.py on port $COMFYUI_PORT."
  exit 0
fi

print "Sending TERM only to the matching ComfyUI process(es): ${PIDS[*]}"
for pid in "${PIDS[@]}"; do
  kill -TERM "$pid" 2>/dev/null || true
done

for attempt in {1..15}; do
  remaining=0
  for pid in "${PIDS[@]}"; do
    if kill -0 "$pid" 2>/dev/null; then
      remaining=1
    fi
  done
  if (( remaining == 0 )); then
    print "ComfyUI stopped. No SIGKILL was used."
    exit 0
  fi
  sleep 1
done

print -u2 "ComfyUI did not exit after TERM; no force kill was attempted."
print -u2 "Inspect with ./scripts/status-comfyui.sh and stop it manually only after confirming the PID."
exit 1
