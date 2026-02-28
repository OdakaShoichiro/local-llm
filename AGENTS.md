# AGENTS.md

## Project Goal

This workspace is for building and maintaining a fully local generative AI environment on an Apple Silicon Mac mini.

The target system should eventually support:

1. Local LLM inference through Ollama.
2. Local image generation through ComfyUI.
3. Local video generation with audio using MiniMax H3 through ComfyUI.
4. Programmatic invocation of ComfyUI workflows.
5. Future orchestration between Ollama and ComfyUI.
6. Reproducible setup, upgrades, diagnostics, and rollback.

The immediate priority is to establish a reliable MiniMax H3 environment on Apple Silicon.

Do not attempt to build all orchestration functionality at once.

---

## Target Environment

Assume the primary machine is:

- Apple Silicon Mac mini
- Apple M4 family SoC
- 64 GB unified memory
- macOS
- Apple MPS backend
- Ollama already installed and used separately for local LLM inference

Do not assume CUDA, ROCm, NVIDIA GPUs, or Linux-specific behavior.

All implementation choices must prioritize Apple Silicon compatibility.

---

## Architecture

The desired high-level architecture is:

```text
User / future local application
          |
          v
       Ollama
          |
          | prompt / structured JSON
          v
    Orchestration layer
          |
          | HTTP API
          v
       ComfyUI
       /     \
      /       \
 Image models  MiniMax H3
                  |
                  v
           Video + Audio
```

Ollama and ComfyUI are separate services.

Do not tightly couple ComfyUI installation to Ollama.

MiniMax H3 must run through ComfyUI rather than Ollama.

---

## Immediate Milestone

The first milestone is:

> Generate one approximately 5-second MiniMax H3 video with stereo audio locally on the Mac using ComfyUI and MPS.

Use conservative test settings first:

- resolution: approximately 608x352
- duration: approximately 5 seconds
- frame rate: 24 fps
- steps: 10
- batch size: 1

Do not increase resolution, duration, batch size, or step count until the baseline workflow completes successfully.

After the baseline succeeds, higher-quality settings may be tested separately.

---

## Preferred MiniMax H3 Configuration

Prefer the official quality-oriented quantized configuration:

### Diffusion model

`minimax_h3_fl2va_pruned_int8_convrot.safetensors`

Expected location:

```text
ComfyUI/models/diffusion_models/
```

### Text encoder

`qwen3vl_32b_minimax_h3_nvfp4_awq.safetensors`

Expected location:

```text
ComfyUI/models/text_encoders/
```

### Video VAE

`minimax_h3_video_vae_fp16.safetensors`

Expected location:

```text
ComfyUI/models/vae/
```

### Audio VAE

`minimax_h3_audio_vae_fp32.safetensors`

Expected location:

```text
ComfyUI/models/vae/
```

Do not commit model weights to Git.

Model files must be excluded through `.gitignore`.

---

## Fallback Configuration

If the official INT8/NVFP4 configuration cannot currently run reliably on Apple Silicon, a GGUF configuration may be used as a diagnostic fallback.

Possible fallback models include:

```text
MiniMax-H3-FL2VA-Q3_K_M.gguf
qwen3vl-32B-MiniMax-H3-Q2_K.gguf
```

The GGUF configuration is considered a fallback, not the preferred final setup.

Do not silently replace the preferred configuration with GGUF.

Document why fallback was required.

---

## ComfyUI Installation Strategy

Keep ComfyUI isolated from the system Python environment.

Preferred workspace structure:

```text
.
├── AGENTS.md
├── README.md
├── .gitignore
├── scripts/
│   ├── setup.sh
│   ├── start-comfyui.sh
│   ├── check-env.sh
│   └── download-models.sh
├── config/
├── workflows/
├── docs/
└── runtime/
```

Large external repositories, Python environments, models, outputs, and caches should preferably live outside the Git repository.

A suitable runtime layout is:

```text
~/src/local-generative-ai/
├── ComfyUI/
├── .venv/
├── models/
└── output/
```

If another layout is already present, inspect it before changing anything.

Do not duplicate large models unnecessarily.

---

## Python

Use a project-specific Python virtual environment.

The known working reference environment used:

- Python 3.13
- PyTorch nightly
- MPS

However, do not blindly pin these versions if newer stable versions now provide equivalent MiniMax H3 support.

Before changing PyTorch or ComfyUI versions:

1. inspect the current environment;
2. check upstream compatibility;
3. record the existing versions;
4. make the smallest necessary change.

Never overwrite a working environment without making rollback possible.

---

## Apple Silicon Requirements

MiniMax H3 currently requires special handling on Apple Silicon for some INT8/FP8 operations.

The reference implementation uses:

`ComfyUI-AppleSilicon-FP8`

Expected custom-node location:

```text
ComfyUI/custom_nodes/ComfyUI-AppleSilicon-FP8
```

Use MPS wherever possible.

The following environment variables may be required on M4-class hardware:

```bash
export PYTORCH_ENABLE_MPS_FALLBACK=1
export ASFP8_INT8_EXT=off
export ASFP8_FP8_EXT=off
export ASFP8_FP8_NATIVE=off
```

Do not assume these flags will always remain necessary.

Before preserving workarounds permanently, check whether upstream ComfyUI, PyTorch, or the custom node has fixed the issue.

---

## Temporary Patch Policy

A known historical compatibility issue involved:

```text
ComfyUI-AppleSilicon-FP8/_patches/ops_bias_fp8.py
```

and an error similar to:

```text
No backend can handle 'dequantize_int8_embedding'
```

A previous workaround changed handling of a quantized embedding so that ComfyUI's normal gather/decode path was used.

Do NOT automatically apply this patch.

The correct process is:

1. try the current upstream versions without modification;
2. reproduce the error;
3. inspect whether upstream already fixed it;
4. only apply a local patch if still required;
5. document the exact upstream commit/version and reason;
6. make the patch easy to remove.

Any local upstream patch must be documented under:

```text
docs/patches/
```

---

## Model Downloads

Use Hugging Face CLI or another resumable mechanism for large model downloads.

Do not use fragile one-shot download logic where avoidable.

Scripts must:

- create missing destination directories;
- support restart/resume where possible;
- verify that required files exist;
- avoid downloading an already complete model again.

Model downloads should never run implicitly during application startup.

They must be an explicit setup operation.

---

## Storage

Expect the preferred MiniMax H3 model set alone to require roughly 40+ GB.

The full environment may require substantially more once the following are included:

- ComfyUI
- Python environment
- image models
- GGUF fallback models
- generated videos
- caches
- temporary files

Before downloading large models, check available disk space.

If less than approximately 100 GB is free, warn before downloading additional large model sets.

Do not automatically delete existing models or outputs to make space.

---

## Memory Management

64 GB unified memory is enough for the target MiniMax H3 configuration, but memory headroom may be limited.

Treat Ollama and MiniMax H3 as competing for the same unified memory pool.

During H3 generation:

- avoid loading unnecessary Ollama models;
- avoid running another large image-generation model simultaneously;
- avoid multiple concurrent H3 jobs;
- use batch size 1 by default.

Where practical, scripts may check active Ollama models before starting a heavy H3 generation.

Do not automatically terminate Ollama or kill user processes.

If memory pressure is likely to be problematic, report it and provide a safe command the user can run.

---

## Ollama

Ollama is already the local LLM runtime.

Do not replace Ollama with:

- LM Studio
- llama.cpp standalone
- another LLM server

unless explicitly requested.

The initial MiniMax H3 milestone does not require Ollama integration.

Future integration should use Ollama's local HTTP API.

A future workflow may look like:

```text
natural language instruction
        |
        v
      Ollama
        |
        v
structured generation specification
        |
        v
ComfyUI workflow parameters
        |
        v
MiniMax H3
```

Keep interfaces sufficiently modular that the Ollama model can later be replaced without modifying the ComfyUI runtime.

---

## ComfyUI API

Long term, ComfyUI must be usable without manual browser interaction.

Therefore:

- keep workflows exportable as JSON;
- store reusable workflows under `workflows/`;
- avoid workflows that depend on undocumented manual state;
- identify parameters intended for programmatic substitution;
- keep generated output locations predictable.

The first successful manual workflow should later become an API-testable workflow.

Do not begin API orchestration until manual generation is proven stable.

---

## Workflow Versioning

Store ComfyUI workflow JSON files in Git.

Suggested naming:

```text
workflows/
├── minimax-h3-smoke-test.json
├── minimax-h3-quality.json
└── image/
```

Do not store generated images or videos in Git unless they are intentionally tiny fixtures.

Generated media belongs in ignored output directories.

---

## Scripts

Scripts should be idempotent whenever practical.

Use:

```bash
#!/bin/zsh
set -euo pipefail
```

for shell scripts unless there is a concrete reason not to.

Scripts should fail with actionable error messages rather than silently continuing.

Expected scripts:

### `scripts/check-env.sh`

Report:

- macOS version
- Mac model / chip
- unified memory if practical
- free disk space
- Python version
- PyTorch version
- whether MPS is available
- ComfyUI version / commit
- custom node versions / commits
- required model presence
- Ollama status
- currently loaded Ollama models if detectable

Do not modify the machine.

### `scripts/start-comfyui.sh`

Start ComfyUI with required Apple Silicon environment variables.

Default binding:

```text
127.0.0.1:8188
```

Do not expose ComfyUI to the LAN by default.

### `scripts/download-models.sh`

Explicitly download required MiniMax H3 model files.

Do not run automatically.

### `scripts/setup.sh`

Perform only reproducible dependency setup.

Do not overwrite arbitrary user configuration.

---

## Security

Services should bind to localhost by default.

Use:

```text
127.0.0.1
```

rather than:

```text
0.0.0.0
```

unless LAN access is explicitly requested.

Do not:

- open firewall ports automatically;
- expose Ollama or ComfyUI publicly;
- store credentials in Git;
- commit Hugging Face tokens;
- add secrets directly to scripts.

Use environment variables or macOS-native secure storage for secrets where required.

---

## Git Policy

Never commit:

- model weights;
- Python virtual environments;
- generated images;
- generated videos;
- caches;
- temporary files;
- API tokens;
- Hugging Face credentials;
- Ollama model storage.

Create a comprehensive `.gitignore`.

Do commit:

- scripts;
- documentation;
- workflow JSON;
- configuration templates;
- version records;
- patches that are genuinely required;
- troubleshooting notes.

---

## Change Policy

Before making significant changes:

1. inspect the current repository;
2. inspect the existing local installation;
3. understand what is already working;
4. prefer incremental modifications;
5. preserve rollback paths.

Do not:

- reinstall Homebrew;
- replace the user's system Python;
- delete Ollama models;
- delete existing ComfyUI models;
- recursively remove unknown directories;
- use `sudo` unless absolutely necessary;
- make unrelated system configuration changes.

If `sudo` appears necessary, stop and explain why before using it.

---

## Upstream Verification

MiniMax H3, ComfyUI, PyTorch MPS, and Apple Silicon custom nodes are rapidly evolving.

Before applying compatibility workarounds, verify current upstream state from primary sources.

Prefer:

1. official ComfyUI documentation/repository;
2. official MiniMax model/repository;
3. PyTorch documentation/issues;
4. upstream repository for the Apple Silicon custom node.

Treat blog posts and personal notes as useful tested references, not permanent source-of-truth version constraints.

---

## Reproducibility

Record known-working versions in a machine-readable or easily readable form.

For example:

```text
docs/environment.md
```

should contain:

```text
macOS:
Chip:
Memory:
ComfyUI commit:
Python:
PyTorch:
torchvision:
torchaudio:
ComfyUI-AppleSilicon-FP8 commit:
MiniMax H3 model filenames:
Known required environment variables:
Known local patches:
Smoke-test settings:
Smoke-test result:
```

Once the first generation succeeds, capture these values immediately.

---

## Validation

A successful MiniMax H3 smoke test means:

1. ComfyUI starts without fatal errors.
2. MPS is available.
3. All required H3 models load.
4. A roughly 608x352 / 5 second / 24 fps / 10-step generation completes.
5. An output video file is produced.
6. Video playback succeeds.
7. Stereo audio is present.
8. No unrecoverable out-of-memory error occurs.
9. The workflow can be rerun after restarting ComfyUI.

Record:

- elapsed generation time;
- peak memory pressure if practical;
- output dimensions;
- duration;
- audio presence;
- model configuration;
- seed;
- step count.

---

## Performance Philosophy

Correctness and reproducibility come before optimization.

Do not prematurely optimize Metal kernels, compile custom native extensions, or alter upstream code simply to reduce generation time.

First achieve:

```text
works
→ reproducible
→ observable
→ stable
→ automated
→ optimized
```

in that order.

---

## Initial Task Order

Unless the repository already contains completed equivalents, work in this order:

1. Inspect the machine and repository.
2. Create/update `.gitignore`.
3. Create `scripts/check-env.sh`.
4. Record current environment.
5. Establish isolated ComfyUI/Python environment.
6. Install required Apple Silicon support.
7. Add explicit model download tooling.
8. Obtain the official MiniMax H3 workflow.
9. Start ComfyUI locally.
10. Run the conservative H3 smoke test.
11. Record the result and exact working versions.
12. Only after successful generation, improve startup/setup automation.
13. Only after the H3 environment is stable, add image-generation models.
14. Only after both are stable, design Ollama → ComfyUI orchestration.

---

## Definition of Done for Phase 1

Phase 1 is complete when this repository contains enough scripts and documentation that the same Mac can be returned to a known-working MiniMax H3 configuration without relying on memory or undocumented manual steps.

At minimum:

```text
AGENTS.md
README.md
.gitignore
scripts/check-env.sh
scripts/setup.sh
scripts/start-comfyui.sh
scripts/download-models.sh
workflows/minimax-h3-smoke-test.json
docs/environment.md
docs/troubleshooting.md
```

and at least one verified local MiniMax H3 generation must have completed successfully.

---

## Reporting

When working on this repository, finish each substantial task by reporting:

- files changed;
- commands run;
- versions detected or installed;
- validation performed;
- failures or warnings;
- any upstream workaround introduced;
- recommended next action.

Do not report a component as working unless it was actually executed or validated.

If a long-running MiniMax H3 generation is impractical during a coding task, distinguish clearly between:

- setup verified;
- model loading verified;
- workflow queued;
- full generation verified.

Never conflate these states.