#!/bin/zsh
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
source "$REPO_ROOT/scripts/lib/mise-env.zsh"

RUNTIME_ROOT="${LOCAL_GEN_AI_ROOT:-$REPO_ROOT/../local-generative-ai-runtime}"
COMFYUI_DIR="${COMFYUI_DIR:-$RUNTIME_ROOT/ComfyUI}"
COMFYUI_HOST="${COMFYUI_HOST:-127.0.0.1}"
COMFYUI_PORT="${COMFYUI_PORT:-8188}"
API_URL="http://$COMFYUI_HOST:$COMFYUI_PORT"

section() {
  print "\n== $1 =="
}

print_value() {
  printf '%-28s %s\n' "$1" "$2"
}

section "service"
print_value "endpoint" "$API_URL"
process_matches="$(ps -axo pid=,command= | awk -v main="$COMFYUI_DIR/main.py" -v port="$COMFYUI_PORT" 'index($0, main) && index($0, "--port " port) {print}')"
if [[ -n "$process_matches" ]]; then
  print_value "process" "running"
  print -r -- "$process_matches"
else
  print_value "process" "not found"
fi

system_stats="$(curl -fsS --connect-timeout 3 "$API_URL/system_stats" 2>/dev/null || true)"
if [[ -n "$system_stats" ]] && jq -e . >/dev/null 2>&1 <<< "$system_stats"; then
  print_value "api" "reachable"
  print_value "comfyui" "$(jq -r '.system.comfyui_version // "unknown"' <<< "$system_stats")"
  print_value "pytorch" "$(jq -r '.system.pytorch_version // "unknown"' <<< "$system_stats")"
  print_value "device" "$(jq -r '[.devices[]?.type] | join(",") // "unknown"' <<< "$system_stats")"
  print_value "memory_free" "$(jq -r '([.devices[]?.vram_free] | add // 0) / 1073741824 | "\(. * 100 | round / 100) GiB"' <<< "$system_stats")"
else
  print_value "api" "not reachable"
fi

queue="$(curl -fsS --connect-timeout 3 "$API_URL/queue" 2>/dev/null || true)"
if [[ -n "$queue" ]] && jq -e . >/dev/null 2>&1 <<< "$queue"; then
  print_value "queue_running" "$(jq -r '(.queue_running // []) | length' <<< "$queue")"
  print_value "queue_pending" "$(jq -r '(.queue_pending // []) | length' <<< "$queue")"
else
  print_value "queue" "unavailable"
fi

section "storage"
free_kib="$(df -Pk "$REPO_ROOT" | awk 'NR==2 {print $4}')"
free_gib="$(awk -v kib="$free_kib" 'BEGIN {printf "%.1f GiB", kib/1024/1024}')"
print_value "free_disk" "$free_gib"
if [[ -d "$COMFYUI_DIR/output" ]]; then
  print_value "comfyui_output" "$(du -sh "$COMFYUI_DIR/output" | awk '{print $1}')"
fi
if (( free_kib < 104857600 )); then
  print_value "warning" "less than 100 GiB free; do not add models"
fi

section "memory"
if command -v memory_pressure >/dev/null 2>&1; then
  memory_report="$(memory_pressure -Q 2>&1 || true)"
  free_percent="$(print -r -- "$memory_report" | awk -F': ' '/free percentage/ {print $2; exit}')"
  print_value "free_percent" "${free_percent:-unknown}"
else
  print_value "memory_pressure" "command not found"
fi
if command -v sysctl >/dev/null 2>&1; then
  print_value "swap" "$(sysctl vm.swapusage 2>&1 | sed 's/^vm.swapusage: //')"
fi

section "ollama"
if command -v ollama >/dev/null 2>&1; then
  print_value "version" "$(ollama --version 2>&1)"
  print "$(ollama ps 2>&1 || true)"
else
  print_value "status" "ollama command not found"
fi

section "logs"
print_value "foreground" "./scripts/start-comfyui.sh (logs via mise COMFYUI_LOG_FILE)"
if [[ -f "$RUNTIME_ROOT/logs/comfyui.log" ]]; then
  print_value "log_file" "$RUNTIME_ROOT/logs/comfyui.log"
  print_value "log_size" "$(du -h "$RUNTIME_ROOT/logs/comfyui.log" | awk '{print $1}')"
else
  print_value "log_file" "not created; run ./scripts/start-comfyui.sh"
fi
