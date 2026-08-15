#!/bin/zsh
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
source "$REPO_ROOT/scripts/lib/mise-env.zsh"

RUNTIME_ROOT="${LOCAL_GEN_AI_ROOT:-$REPO_ROOT/../local-generative-ai-runtime}"
COMFYUI_DIR="${COMFYUI_DIR:-$RUNTIME_ROOT/ComfyUI}"
VENV_DIR="${COMFYUI_VENV:-$RUNTIME_ROOT/.venv}"
COMFYUI_HOST="${COMFYUI_HOST:-127.0.0.1}"
COMFYUI_PORT="${COMFYUI_PORT:-8188}"
COMFYUI_OUTPUT_DIR="${COMFYUI_OUTPUT_DIR:-$COMFYUI_DIR/output}"
WORKFLOW="$REPO_ROOT/workflows/sd15-smoke-test-api.json"
PROMPT_OVERRIDE=""
NEGATIVE_PROMPT_OVERRIDE=""
SEED_OVERRIDE=""
WIDTH_OVERRIDE=""
HEIGHT_OVERRIDE=""
STEPS_OVERRIDE=""
CFG_OVERRIDE=""
OUTPUT_PREFIX_OVERRIDE=""
TIMEOUT_SECONDS="900"
CLIENT_ID="local-llm-image-run"

fail() {
  print -u2 "error: $1"
  exit 1
}

usage() {
  cat <<'EOF'
Usage: ./scripts/run-image.sh [options]

Submit the versioned Stable Diffusion 1.5 API workflow to local ComfyUI,
wait for successful execution, and validate the generated PNG with Pillow.

Options:
  --workflow PATH              API workflow JSON
  --prompt TEXT                replace the positive prompt
  --negative-prompt TEXT       replace the negative prompt
  --seed INTEGER               replace the random seed
  --width INTEGER              replace image width
  --height INTEGER             replace image height
  --steps INTEGER              replace sampler steps
  --cfg NUMBER                 replace CFG scale
  --output-prefix NAME         output prefix (letters, numbers, ., _, - only)
  --timeout-seconds INTEGER    maximum wait time (default: 900)
  --client-id NAME             ComfyUI client id
  -h, --help                   show this help

The default is a conservative 512x512 / batch 1 / 12-step SD1.5 workflow.
The output is written under COMFYUI_OUTPUT_DIR/pictures/ with a JSON sidecar.
The script refuses to queue an image while another ComfyUI job is running.
EOF
}

require_command() {
  command -v "$1" >/dev/null 2>&1 || fail "$1 is required"
}

positive_integer() {
  [[ "$1" =~ '^[0-9]+$' ]] && (( 10#$1 > 0 ))
}

positive_number() {
  awk -v value="$1" 'BEGIN { exit !(value ~ /^[0-9]+([.][0-9]+)?$/ && value > 0) }'
}

while (( $# > 0 )); do
  case "$1" in
    --workflow)
      (( $# >= 2 )) || fail "--workflow requires a path"
      WORKFLOW="$2"
      shift 2
      ;;
    --prompt)
      (( $# >= 2 )) || fail "--prompt requires text"
      PROMPT_OVERRIDE="$2"
      shift 2
      ;;
    --negative-prompt)
      (( $# >= 2 )) || fail "--negative-prompt requires text"
      NEGATIVE_PROMPT_OVERRIDE="$2"
      shift 2
      ;;
    --seed)
      (( $# >= 2 )) || fail "--seed requires an integer"
      SEED_OVERRIDE="$2"
      shift 2
      ;;
    --width)
      (( $# >= 2 )) || fail "--width requires an integer"
      WIDTH_OVERRIDE="$2"
      shift 2
      ;;
    --height)
      (( $# >= 2 )) || fail "--height requires an integer"
      HEIGHT_OVERRIDE="$2"
      shift 2
      ;;
    --steps)
      (( $# >= 2 )) || fail "--steps requires an integer"
      STEPS_OVERRIDE="$2"
      shift 2
      ;;
    --cfg)
      (( $# >= 2 )) || fail "--cfg requires a number"
      CFG_OVERRIDE="$2"
      shift 2
      ;;
    --output-prefix)
      (( $# >= 2 )) || fail "--output-prefix requires a name"
      OUTPUT_PREFIX_OVERRIDE="$2"
      shift 2
      ;;
    --timeout-seconds)
      (( $# >= 2 )) || fail "--timeout-seconds requires an integer"
      TIMEOUT_SECONDS="$2"
      shift 2
      ;;
    --client-id)
      (( $# >= 2 )) || fail "--client-id requires a name"
      CLIENT_ID="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      fail "unknown option: $1"
      ;;
  esac
done

require_command curl
require_command jq
require_command awk
[[ -x "$VENV_DIR/bin/python" ]] || fail "uv-managed Python environment not found at $VENV_DIR; run setup.sh"
[[ -f "$WORKFLOW" ]] || fail "workflow not found: $WORKFLOW"
[[ -f "$COMFYUI_DIR/main.py" ]] || fail "ComfyUI main.py not found at $COMFYUI_DIR"

if [[ "$COMFYUI_HOST" != "127.0.0.1" && "${ALLOW_LAN:-0}" != "1" ]]; then
  fail "non-local binding requires ALLOW_LAN=1; default is 127.0.0.1"
fi

checkpoint="$(jq -er '."4".inputs.ckpt_name' "$WORKFLOW")"
prompt="$(jq -er '."6".inputs.text' "$WORKFLOW")"
negative_prompt="$(jq -er '."7".inputs.text' "$WORKFLOW")"
seed="$(jq -er '."3".inputs.seed' "$WORKFLOW")"
width="$(jq -er '."5".inputs.width' "$WORKFLOW")"
height="$(jq -er '."5".inputs.height' "$WORKFLOW")"
steps="$(jq -er '."3".inputs.steps' "$WORKFLOW")"
cfg="$(jq -er '."3".inputs.cfg' "$WORKFLOW")"
output_prefix="$(jq -er '."9".inputs.filename_prefix' "$WORKFLOW")"
media_directory="pictures"

[[ -n "$PROMPT_OVERRIDE" ]] && prompt="$PROMPT_OVERRIDE"
[[ -n "$NEGATIVE_PROMPT_OVERRIDE" ]] && negative_prompt="$NEGATIVE_PROMPT_OVERRIDE"
[[ -n "$SEED_OVERRIDE" ]] && seed="$SEED_OVERRIDE"
[[ -n "$WIDTH_OVERRIDE" ]] && width="$WIDTH_OVERRIDE"
[[ -n "$HEIGHT_OVERRIDE" ]] && height="$HEIGHT_OVERRIDE"
[[ -n "$STEPS_OVERRIDE" ]] && steps="$STEPS_OVERRIDE"
[[ -n "$CFG_OVERRIDE" ]] && cfg="$CFG_OVERRIDE"
[[ -n "$OUTPUT_PREFIX_OVERRIDE" ]] && output_prefix="$OUTPUT_PREFIX_OVERRIDE"

positive_integer "$seed" || fail "seed must be a positive integer"
positive_integer "$width" || fail "width must be a positive integer"
positive_integer "$height" || fail "height must be a positive integer"
positive_integer "$steps" || fail "steps must be a positive integer"
positive_integer "$TIMEOUT_SECONDS" || fail "timeout-seconds must be a positive integer"
positive_number "$cfg" || fail "cfg must be a positive number"
[[ -n "$prompt" ]] || fail "prompt must not be empty"
[[ "$output_prefix" =~ '^[A-Za-z0-9_.-]+$' ]] || fail "output-prefix may contain only letters, numbers, ., _, and -"
[[ -s "$COMFYUI_DIR/models/checkpoints/$checkpoint" ]] || fail "checkpoint not found at $COMFYUI_DIR/models/checkpoints/$checkpoint; run download-image-model.sh"
comfy_output_prefix="$media_directory/$output_prefix"

API_URL="http://$COMFYUI_HOST:$COMFYUI_PORT"
curl -fsS --connect-timeout 5 "$API_URL/system_stats" >/dev/null \
  || fail "ComfyUI is not reachable at $API_URL; start it with ./scripts/start-comfyui.sh"

queue="$(curl -fsS "$API_URL/queue")" || fail "could not read ComfyUI queue"
queue_running="$(jq -r '(.queue_running // []) | length' <<< "$queue")"
queue_pending="$(jq -r '(.queue_pending // []) | length' <<< "$queue")"
if (( queue_running > 0 || queue_pending > 0 )); then
  fail "ComfyUI queue is not empty (running=$queue_running pending=$queue_pending); do not run image and H3 jobs concurrently"
fi

rendered_workflow="$(mktemp "${TMPDIR:-/tmp}/local-llm-image-workflow.XXXXXX")"
response_file="$(mktemp "${TMPDIR:-/tmp}/local-llm-image-response.XXXXXX")"
trap 'rm -f "$rendered_workflow" "$response_file"' EXIT

jq \
  --arg prompt "$prompt" \
  --arg negative_prompt "$negative_prompt" \
  --argjson seed "$seed" \
  --argjson width "$width" \
  --argjson height "$height" \
  --argjson steps "$steps" \
  --argjson cfg "$cfg" \
  --arg output_prefix "$comfy_output_prefix" \
  '."3".inputs.seed = $seed
   | ."3".inputs.steps = $steps
   | ."3".inputs.cfg = $cfg
   | ."5".inputs.width = $width
   | ."5".inputs.height = $height
   | ."6".inputs.text = $prompt
   | ."7".inputs.text = $negative_prompt
   | ."9".inputs.filename_prefix = $output_prefix' \
  "$WORKFLOW" > "$rendered_workflow"

print "Submitting image workflow to $API_URL"
print "Parameters: ${width}x${height}, ${steps} steps, CFG ${cfg}, seed ${seed}"
response="$(jq -n --slurpfile prompt "$rendered_workflow" --arg client_id "$CLIENT_ID" \
  '{prompt: $prompt[0], client_id: $client_id}' \
  | curl -fsS -X POST "$API_URL/prompt" \
      -H 'Content-Type: application/json' --data-binary @-)"
print -r -- "$response" > "$response_file"

prompt_id="$(jq -er '.prompt_id' "$response_file")" \
  || fail "ComfyUI did not return prompt_id: $(cat "$response_file")"
node_errors="$(jq -c '.node_errors // {}' "$response_file")"
[[ "$node_errors" == "{}" ]] || fail "ComfyUI rejected workflow $prompt_id: $node_errors"
print "Queued prompt: $prompt_id"

started_at="$(date +%s)"
last_reported=-1
history_payload='{}'
while true; do
  history_payload="$(curl -fsS "$API_URL/history/$prompt_id")" \
    || fail "failed to read ComfyUI history for $prompt_id"
  if jq -e --arg id "$prompt_id" 'has($id)' >/dev/null <<< "$history_payload"; then
    execution_status="$(jq -r --arg id "$prompt_id" '.[$id].status.status_str // empty' <<< "$history_payload")"
    case "$execution_status" in
      success)
        print "ComfyUI execution succeeded: $prompt_id"
        break
        ;;
      error|exception)
        jq -c --arg id "$prompt_id" '.[$id].status' <<< "$history_payload" >&2
        fail "ComfyUI execution failed: $prompt_id"
        ;;
    esac
  fi
  now="$(date +%s)"
  elapsed=$(( now - started_at ))
  if (( elapsed >= TIMEOUT_SECONDS )); then
    fail "timed out after ${TIMEOUT_SECONDS}s waiting for $prompt_id"
  fi
  if (( elapsed / 15 > last_reported )); then
    print "Waiting for completion: ${elapsed}s elapsed"
    last_reported=$(( elapsed / 15 ))
  fi
  sleep 5
done

output_info="$(jq -er --arg id "$prompt_id" '
  .[$id].outputs
  | to_entries[]?.value.images[]?
  | select((.type // "output") == "output" and (.filename | test("\\.(png|jpg|jpeg|webp)$"; "i")))
  | [(.subfolder // ""), .filename]
  | @tsv' <<< "$history_payload" | head -n 1)" \
  || fail "no image output was reported for $prompt_id"
output_subfolder="${output_info%%$'\t'*}"
output_filename="${output_info#*$'\t'}"
[[ "$output_subfolder" != /* && "$output_subfolder" != *..* ]] \
  || fail "unsafe ComfyUI output subfolder: $output_subfolder"
[[ "$output_subfolder" == "$media_directory" || "$output_subfolder" == "$media_directory/"* ]] \
  || fail "image output was not written under $media_directory/: $output_subfolder"
output_path="$COMFYUI_OUTPUT_DIR"
[[ -z "$output_subfolder" ]] || output_path="$output_path/$output_subfolder"
output_path="$output_path/$output_filename"
[[ -f "$output_path" ]] || fail "ComfyUI reported a missing output: $output_path"

print "Validating output with Pillow: $output_path"
"$VENV_DIR/bin/python" - "$output_path" "$width" "$height" <<'PY'
import json
import os
import sys

from PIL import Image

path, expected_width, expected_height = sys.argv[1:]
expected_size = (int(expected_width), int(expected_height))
with Image.open(path) as image:
    image.load()
    if image.size != expected_size:
        raise SystemExit(f"unexpected dimensions: {image.size} (expected {expected_size})")
    if image.mode not in {"RGB", "RGBA"}:
        raise SystemExit(f"unexpected image mode: {image.mode}")
print(json.dumps({
        "format": image.format,
        "mode": image.mode,
        "width": image.width,
        "height": image.height,
        "file_size": os.path.getsize(path),
}, ensure_ascii=False))
PY

metadata_path="${output_path%.*}.json"
jq -n \
  --arg generated_at "$(date -Iseconds)" \
  --arg kind "image" \
  --arg output_path "$output_path" \
  --arg output_filename "$output_filename" \
  --arg output_directory "$media_directory" \
  --arg output_prefix "$comfy_output_prefix" \
  --arg prompt_id "$prompt_id" \
  --arg workflow "$WORKFLOW" \
  --arg checkpoint "$checkpoint" \
  --arg prompt "$prompt" \
  --arg negative_prompt "$negative_prompt" \
  --argjson seed "$seed" \
  --argjson width "$width" \
  --argjson height "$height" \
  --argjson steps "$steps" \
  --argjson cfg "$cfg" \
  '{generated_at: $generated_at, kind: $kind, output_path: $output_path, output_filename: $output_filename, output_directory: $output_directory, output_prefix: $output_prefix, prompt_id: $prompt_id, workflow: $workflow, model: {checkpoint: $checkpoint}, parameters: {prompt: $prompt, negative_prompt: $negative_prompt, seed: $seed, width: $width, height: $height, steps: $steps, cfg: $cfg}}' \
  > "$metadata_path"
print "Metadata written: $metadata_path"
print "Image API run completed and output validated: $output_path"
