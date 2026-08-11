# 環境記録

このファイルは、実際に検証できた状態だけを記録します。未実行の項目を「working」と記載しません。

## 現在の記録

最終確認日: 2026-08-11
状態: **Phase 1完了。公式H3モデル配置、MPS生成、音声付きMP4、再起動後の再実行を検証済み。**

| 項目 | 値 |
|---|---|
| OS | macOS 26.6.1 (Build 25G76) |
| Model | Mac mini (Mac16,11) |
| Chip | Apple M4 Pro、14 cores |
| Memory | 64 GB unified memory |
| 空き容量 | 約110 GiB（H3モデル配置・検証後、2026-08-11確認） |
| mise | 2026.8.3（更新候補の警告あり） |
| mise project config trust | 済み（2026-08-11） |
| mise管理Python | 3.13.15 |
| mise管理uv | 0.12.3 |
| mise lock | macOS arm64向けPython 3.13.15 / uv 0.12.3を生成済み |
| Host Python | 3.14.6 (`/opt/homebrew/bin/python3`、プロジェクトでは使用しない） |
| Host PyTorch | 未導入 |
| Host MPS | プロジェクト環境で available=True |
| Ollama | 0.32.6 |
| Ollama loaded models | なし（確認時点） |
| ComfyUI | 外部ランタイムに導入済み。0.31.0 |
| ComfyUI commit | `62b3c94b` |
| uv-managed Python environment | 作成済み。`../local-generative-ai-runtime/.venv` |
| ComfyUI-AppleSilicon-FP8 | 導入済み |
| ComfyUI-AppleSilicon-FP8 commit | `911294c` |
| H3モデル | 公式4ファイルを配置済み。合計約42.5GB |
| ローカルパッチ | なし |
| Smoke test | 成功。API実行2回、2回目はComfyUI再起動後 |

## 目標構成

| 項目 | 目標値 |
|---|---|
| ComfyUI | `62b3c94b`（起動確認済み） |
| Python | `mise.toml`で3.13.15を選択 |
| uv | `mise.toml`で0.12.3を選択 |
| PyTorch | `2.13.0`、MPS built/availableを確認済み |
| ComfyUI-AppleSilicon-FP8 | `911294c`（読込確認済み） |
| H3モデル | 公式INT8/NVFP4構成、4ファイル配置済み |
| 環境変数 | `PYTORCH_ENABLE_MPS_FALLBACK=1`、`HF_HUB_DISABLE_XET=1` |
| パッチ | 必要時のみ `docs/patches/` に記録 |
| Smoke test | 608x352、約5秒、24 fps、10 steps、batch 1、ステレオ音声 |

## 生成結果

```text
Run date: 2026-08-11
mise: 2026.8.3
mise Python: 3.13.15
uv: 0.12.3
ComfyUI: 0.31.0 / 62b3c94b
Python: 3.13.15
PyTorch: 2.13.0
torchvision: 0.28.0
torchaudio: 2.11.0
ComfyUI-AppleSilicon-FP8 commit: 911294c
Environment variables (from mise): PYTORCH_ENABLE_MPS_FALLBACK=1, HF_HUB_DISABLE_XET=1; ASFP8_* unset
Diffusion model: minimax_h3_fl2va_pruned_int8_convrot.safetensors
Text encoder: qwen3vl_32b_minimax_h3_nvfp4_awq.safetensors
Video VAE: minimax_h3_video_vae_fp16.safetensors
Audio VAE: minimax_h3_audio_vae_fp32.safetensors
Seed: 42
Steps: 10
Width x height: 608x352
Frames / fps / duration: 124 / 24 / 5.1667 seconds
Elapsed time: 16:50 (second run; first run 17:11)
Output path: ../local-generative-ai-runtime/ComfyUI/output/minimax-h3-smoke-test_00002_.mp4
Video playback: PyAV decoded all 124 H.264 frames successfully
Audio channels / sample rate: 2 (stereo) / 32000 Hz AAC
Memory pressure: observed free unified memory minimum approximately 10 GiB; no unrecoverable OOM
Result: success twice; second run succeeded after restarting ComfyUI
uv pip freeze: torch 2.13.0, torchvision 0.28.0, torchaudio 2.11.0, av 18.0.0, mtlflashattn 0.2.0, ninja 1.13.0, transformers 5.15.0
Notes: AppleSilicon-FP8 self-check reported a mismatch and selected ComfyUI's standard INT8 path; no local upstream patch was applied.
API automation: `scripts/run-h3.sh` succeeded on 2026-08-11; prompt `a2e3357c-a435-45bc-93ea-c3ea535ad5a7`; output prefix `minimax-h3-api-automation`; API completion and PyAV output validation passed.
```
