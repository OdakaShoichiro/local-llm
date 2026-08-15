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
WORKFLOW="$REPO_ROOT/workflows/minimax-h3-smoke-test-api.json"
PROMPT_OVERRIDE=""
SEED_OVERRIDE=""
WIDTH_OVERRIDE=""
HEIGHT_OVERRIDE=""
DURATION_OVERRIDE=""
FRAMES_OVERRIDE=""
FPS_OVERRIDE=""
STEPS_OVERRIDE=""
OUTPUT_PREFIX_OVERRIDE=""
TIMEOUT_SECONDS="3600"
CLIENT_ID="local-llm-h3-run"

fail() {
  print -u2 "error: $1"
  exit 1
}

usage() {
  cat <<'EOF'
Usage: ./scripts/run-h3.sh [options]

Submit the versioned MiniMax H3 API workflow to a local ComfyUI, wait for
successful execution, and validate the generated MP4 with PyAV.

Options:
  --workflow PATH          API workflow JSON
  --prompt TEXT            replace the H3 prompt
  --seed INTEGER           replace the random seed
  --width INTEGER          replace the video width
  --height INTEGER         replace the video height
  --duration SECONDS       target duration; converted to an H3-compatible frame count
  --frames INTEGER         replace the H3 frame count directly
  --fps INTEGER            replace the output frame rate
  --steps INTEGER          replace scheduler steps
  --output-prefix NAME     output prefix (letters, numbers, ., _, - only)
  --timeout-seconds INTEGER maximum wait time (default: 3600)
  --client-id NAME         ComfyUI client id
  -h, --help               show this help

The default is the conservative 608x352 / 124 frames / 24 fps / 10 steps
workflow. The output is written under COMFYUI_OUTPUT_DIR/videos/ with a JSON
sidecar. ComfyUI must already be running on localhost.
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
    --duration)
      (( $# >= 2 )) || fail "--duration requires seconds"
      DURATION_OVERRIDE="$2"
      shift 2
      ;;
    --frames|--length)
      (( $# >= 2 )) || fail "--frames requires an integer"
      FRAMES_OVERRIDE="$2"
      shift 2
      ;;
    --fps)
      (( $# >= 2 )) || fail "--fps requires an integer"
      FPS_OVERRIDE="$2"
      shift 2
      ;;
    --steps)
      (( $# >= 2 )) || fail "--steps requires an integer"
      STEPS_OVERRIDE="$2"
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

seed="$(jq -er '."15".inputs.noise_seed' "$WORKFLOW")"
width="$(jq -er '."104".inputs.width' "$WORKFLOW")"
height="$(jq -er '."104".inputs.height' "$WORKFLOW")"
frames="$(jq -er '."104".inputs.length' "$WORKFLOW")"
fps="$(jq -er '."91".inputs.fps' "$WORKFLOW")"
steps="$(jq -er '."9".inputs.steps' "$WORKFLOW")"
prompt="$(jq -er '."104".inputs.prompt' "$WORKFLOW")"
output_prefix="$(jq -er '."92".inputs.filename_prefix' "$WORKFLOW")"
media_directory="videos"
diffusion_model="$(jq -er '."6".inputs.unet_name' "$WORKFLOW")"
text_encoder="$(jq -er '."13".inputs.clip_name' "$WORKFLOW")"
video_vae="$(jq -er '."11".inputs.vae_name' "$WORKFLOW")"
audio_vae="$(jq -er '."24".inputs.vae_name' "$WORKFLOW")"

[[ -n "$PROMPT_OVERRIDE" ]] && prompt="$PROMPT_OVERRIDE"
[[ -n "$SEED_OVERRIDE" ]] && seed="$SEED_OVERRIDE"
[[ -n "$WIDTH_OVERRIDE" ]] && width="$WIDTH_OVERRIDE"
[[ -n "$HEIGHT_OVERRIDE" ]] && height="$HEIGHT_OVERRIDE"
[[ -n "$FPS_OVERRIDE" ]] && fps="$FPS_OVERRIDE"
[[ -n "$STEPS_OVERRIDE" ]] && steps="$STEPS_OVERRIDE"
[[ -n "$OUTPUT_PREFIX_OVERRIDE" ]] && output_prefix="$OUTPUT_PREFIX_OVERRIDE"

positive_integer "$seed" || fail "seed must be a positive integer"
positive_integer "$width" || fail "width must be a positive integer"
positive_integer "$height" || fail "height must be a positive integer"
positive_integer "$fps" || fail "fps must be a positive integer"
positive_integer "$steps" || fail "steps must be a positive integer"
positive_integer "$TIMEOUT_SECONDS" || fail "timeout-seconds must be a positive integer"
[[ -n "$prompt" ]] || fail "prompt must not be empty"
[[ "$output_prefix" =~ '^[A-Za-z0-9_.-]+$' ]] || fail "output-prefix may contain only letters, numbers, ., _, and -"
comfy_output_prefix="$media_directory/$output_prefix"

if [[ -n "$DURATION_OVERRIDE" && -n "$FRAMES_OVERRIDE" ]]; then
  fail "use either --duration or --frames, not both"
fi
if [[ -n "$DURATION_OVERRIDE" ]]; then
  positive_number "$DURATION_OVERRIDE" || fail "duration must be a positive number"
  frames="$(awk -v duration="$DURATION_OVERRIDE" -v rate="$fps" 'BEGIN { raw=duration*rate; n=int((raw-4)/4+0.5); if (n < 0) n=0; print 4*n+4 }')"
elif [[ -n "$FRAMES_OVERRIDE" ]]; then
  frames="$FRAMES_OVERRIDE"
fi
positive_integer "$frames" || fail "frames must be a positive integer"

API_URL="http://$COMFYUI_HOST:$COMFYUI_PORT"
curl -fsS --connect-timeout 5 "$API_URL/system_stats" >/dev/null \
  || fail "ComfyUI is not reachable at $API_URL; start it with ./scripts/start-comfyui.sh"

rendered_workflow="$(mktemp "${TMPDIR:-/tmp}/local-llm-h3-workflow.XXXXXX")"
response_file="$(mktemp "${TMPDIR:-/tmp}/local-llm-h3-response.XXXXXX")"
trap 'rm -f "$rendered_workflow" "$response_file"' EXIT

jq \
  --arg prompt "$prompt" \
  --argjson seed "$seed" \
  --argjson width "$width" \
  --argjson height "$height" \
  --argjson frames "$frames" \
  --argjson fps "$fps" \
  --argjson steps "$steps" \
  --arg output_prefix "$comfy_output_prefix" \
  '."15".inputs.noise_seed = $seed
   | ."104".inputs.prompt = $prompt
   | ."104".inputs.width = $width
   | ."104".inputs.height = $height
   | ."104".inputs.length = $frames
   | ."91".inputs.fps = $fps
   | ."9".inputs.steps = $steps
   | ."92".inputs.filename_prefix = $output_prefix' \
  "$WORKFLOW" > "$rendered_workflow"

print "Submitting H3 workflow to $API_URL"
print "Parameters: ${width}x${height}, ${frames} frames, ${fps} fps, ${steps} steps, seed ${seed}"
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
  if (( elapsed / 30 > last_reported )); then
    print "Waiting for completion: ${elapsed}s elapsed"
    last_reported=$(( elapsed / 30 ))
  fi
  sleep 5
done

output_info="$(jq -er --arg id "$prompt_id" '
  .[$id].outputs
  | to_entries[]?.value.images[]?
  | select((.type // "output") == "output" and (.filename | test("\\.(mp4|webm|mov)$"; "i")))
  | [(.subfolder // ""), .filename]
  | @tsv' <<< "$history_payload" | head -n 1)" \
  || fail "no video output was reported for $prompt_id"
output_subfolder="${output_info%%$'\t'*}"
output_filename="${output_info#*$'\t'}"
[[ "$output_subfolder" != /* && "$output_subfolder" != *..* ]] \
  || fail "unsafe ComfyUI output subfolder: $output_subfolder"
[[ "$output_subfolder" == "$media_directory" || "$output_subfolder" == "$media_directory/"* ]] \
  || fail "video output was not written under $media_directory/: $output_subfolder"
output_path="$COMFYUI_OUTPUT_DIR"
[[ -z "$output_subfolder" ]] || output_path="$output_path/$output_subfolder"
output_path="$output_path/$output_filename"
[[ -f "$output_path" ]] || fail "ComfyUI reported a missing output: $output_path"

print "Validating output with PyAV: $output_path"
"$VENV_DIR/bin/python" - "$output_path" "$width" "$height" "$fps" "$frames" <<'PY'
import json
import sys

import av

path, expected_width, expected_height, expected_fps, expected_frames = sys.argv[1:]
expected_width = int(expected_width)
expected_height = int(expected_height)
expected_fps = float(expected_fps)
expected_frames = int(expected_frames)

container = av.open(path)
video_streams = [stream for stream in container.streams if stream.type == "video"]
audio_streams = [stream for stream in container.streams if stream.type == "audio"]
if not video_streams:
    raise SystemExit("output has no video stream")
if not audio_streams:
    raise SystemExit("output has no audio stream")

video = video_streams[0]
audio = audio_streams[0]
decoded_frames = sum(1 for _ in container.decode(video=video.index))
actual_fps = float(video.average_rate) if video.average_rate else 0.0
audio_channels = int(audio.codec_context.channels or 0)
audio_sample_rate = int(audio.sample_rate or audio.codec_context.sample_rate or 0)

if video.width != expected_width or video.height != expected_height:
    raise SystemExit(f"unexpected dimensions: {video.width}x{video.height}")
if decoded_frames != expected_frames:
    raise SystemExit(f"unexpected decoded frame count: {decoded_frames} (expected {expected_frames})")
if abs(actual_fps - expected_fps) > 0.25:
    raise SystemExit(f"unexpected fps: {actual_fps} (expected {expected_fps})")
if audio_channels != 2:
    raise SystemExit(f"expected stereo audio, got {audio_channels} channels")
if audio_sample_rate != 32000:
    raise SystemExit(f"expected 32000Hz audio, got {audio_sample_rate}Hz")

video_duration = float(video.duration * video.time_base) if video.duration and video.time_base else 0.0
audio_duration = float(audio.duration * audio.time_base) if audio.duration and audio.time_base else 0.0
print(json.dumps({
    "format": container.format.name,
    "video_codec": video.codec_context.name,
    "width": video.width,
    "height": video.height,
    "decoded_frames": decoded_frames,
    "fps": actual_fps,
    "video_duration": video_duration,
    "audio_codec": audio.codec_context.name,
    "audio_channels": audio_channels,
    "audio_sample_rate": audio_sample_rate,
    "audio_duration": audio_duration,
}, ensure_ascii=False))
PY

metadata_path="${output_path%.*}.json"
jq -n \
  --arg generated_at "$(date -Iseconds)" \
  --arg kind "video" \
  --arg output_path "$output_path" \
  --arg output_filename "$output_filename" \
  --arg output_directory "$media_directory" \
  --arg output_prefix "$comfy_output_prefix" \
  --arg prompt_id "$prompt_id" \
  --arg workflow "$WORKFLOW" \
  --arg diffusion_model "$diffusion_model" \
  --arg text_encoder "$text_encoder" \
  --arg video_vae "$video_vae" \
  --arg audio_vae "$audio_vae" \
  --arg prompt "$prompt" \
  --argjson seed "$seed" \
  --argjson width "$width" \
  --argjson height "$height" \
  --argjson frames "$frames" \
  --argjson fps "$fps" \
  --argjson steps "$steps" \
  '{generated_at: $generated_at, kind: $kind, output_path: $output_path, output_filename: $output_filename, output_directory: $output_directory, output_prefix: $output_prefix, prompt_id: $prompt_id, workflow: $workflow, models: {diffusion_model: $diffusion_model, text_encoder: $text_encoder, video_vae: $video_vae, audio_vae: $audio_vae}, parameters: {prompt: $prompt, seed: $seed, width: $width, height: $height, frames: $frames, fps: $fps, steps: $steps}}' \
  > "$metadata_path"
print "Metadata written: $metadata_path"
print "H3 API run completed and output validated: $output_path"
