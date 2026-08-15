# 環境記録

このファイルは、実際に検証できた状態だけを記録します。未実行の項目を「working」と記載しません。

## 現在の記録

最終確認日: 2026-08-15
状態: **Phase 1〜3完了。H3動画、運用診断、SD1.5画像Smoke testを検証済み。**

| 項目 | 値 |
|---|---|
| OS | macOS 26.6.1 (Build 25G76) |
| Model | Mac mini (Mac16,11) |
| Chip | Apple M4 Pro、14 cores |
| Memory | 64 GB unified memory |
| 空き容量 | 約117.8 GiB（SD1.5配置・画像検証後、2026-08-15確認） |
| mise | 2026.8.6 |
| mise project config trust | 済み（2026-08-11） |
| mise管理Python | 3.13.15 |
| mise管理uv | 0.12.3 |
| mise lock | macOS arm64向けPython 3.13.15 / uv 0.12.3を生成済み |
| Host Python | 3.14.6 (`/opt/homebrew/bin/python3`、プロジェクトでは使用しない） |
| Host PyTorch | 未導入 |
| Host MPS | プロジェクト環境で available=True |
| Ollama | 0.32.9（`ollama ps`時にclient 0.32.13の警告あり） |
| Ollama loaded models | なし（確認時点） |
| ComfyUI | 外部ランタイムに導入済み。0.31.0 |
| ComfyUI commit | `62b3c94b` |
| uv-managed Python environment | 作成済み。`../local-generative-ai-runtime/.venv` |
| ComfyUI-AppleSilicon-FP8 | 導入済み |
| ComfyUI-AppleSilicon-FP8 commit | `911294c` |
| H3モデル | 公式4ファイルを配置済み。合計約42.5GB |
| 画像モデル | `v1-5-pruned-emaonly-fp16.safetensors`、`models/checkpoints/`、約2.1GB |
| ローカルパッチ | なし |
| Smoke test | 成功。API実行2回、2回目はComfyUI再起動後 |
| Image smoke test | 成功。API実行、MPS、512x512 RGB PNG、Pillow検証済み |
| 運用診断 | `status-comfyui.sh`、`stop-comfyui.sh`、`capture-env.sh`を実機確認済み |

## 目標構成

| 項目 | 目標値 |
|---|---|
| ComfyUI | `62b3c94b`（起動確認済み） |
| Python | `mise.toml`で3.13.15を選択 |
| uv | `mise.toml`で0.12.3を選択 |
| PyTorch | `2.13.0`、MPS built/availableを確認済み |
| ComfyUI-AppleSilicon-FP8 | `911294c`（読込確認済み） |
| H3モデル | 公式INT8/NVFP4構成、4ファイル配置済み |
| 環境変数 | `PYTORCH_ENABLE_MPS_FALLBACK=1`、`HF_HUB_DISABLE_XET=1`、`COMFYUI_LOG_FILE`、`LOCAL_GEN_AI_REPORT_DIR`、`SD15_HF_REPO`、`SD15_MODEL_FILE` |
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

## H3プロンプトメタデータサイドカー検証

2026-08-15に、`scripts/run-h3.sh`のJSONサイドカー保存を標準H3 Smoke testで実機確認しました。生成物と同じベース名のJSONに、実際に投入したprompt、seed、解像度、frames、fps、steps、4つのモデル名、workflow、ComfyUIのprompt IDが記録されています。

```text
Run date: 2026-08-15
Prompt ID: 52c72b30-a553-4337-920c-e27cb12df0f1
Output path: ../local-generative-ai-runtime/ComfyUI/output/minimax-h3-metadata-verification_00001_.mp4
Metadata path: ../local-generative-ai-runtime/ComfyUI/output/minimax-h3-metadata-verification_00001_.json
Elapsed time: 16:57
Video / audio: 608x352, 124 frames, 24 fps, H.264, AAC stereo, 32000 Hz
Metadata validation: JSON syntax and verified-run fields matched
Memory pressure: observed free unified memory minimum approximately 12.7 GiB; swap usage approximately 14 GiB; no OOM
Result: H3 execution succeeded and PyAV plus JSON sidecar validation passed
```

## 出力ディレクトリ

`COMFYUI_OUTPUT_DIR`は出力ルートとして扱い、API実行スクリプトが種類別のサブディレクトリを付けます。

```text
<COMFYUI_OUTPUT_DIR>/
├── pictures/   # run-image.shの画像とJSON
└── videos/     # run-h3.shの動画とJSON
```

リポジトリ直下の`output/`を指定した場合も同じ構成になります。過去の検証結果は分類導入前に生成したため、既存の記録にルート直下のパスが残っている場合があります。

## 画像生成結果

```text
Run date: 2026-08-15
Model source: Comfy-Org/stable-diffusion-v1-5-archive
Checkpoint: v1-5-pruned-emaonly-fp16.safetensors
ComfyUI: 0.31.0 / 62b3c94b
Python: 3.13.15
PyTorch: 2.13.0 / MPS available=True
Seed: 42
Steps: 12
CFG: 7.0
Width x height: 512x512
Output path: ../local-generative-ai-runtime/ComfyUI/output/sd15-api-smoke-test_00001_.png
Format / mode: PNG / RGB
Prompt ID: 7b6a00b8-f35d-401c-b0de-d02c40b6325c
Result: API success and Pillow validation passed; H3 queue was empty before submission.
```

## ローカルignore対象へのサンプル

2026-08-15に、`COMFYUI_OUTPUT_DIR=/Users/odakashoichiro/ws/odakashoichiro/local-llm/output`を一時指定して同じ画像workflowを実行しました。今回、既存サンプルを`output/pictures/`へ移動し、`output/`は`.gitignore`の対象として保持しています。

```text
Output path: output/pictures/sd15-local-sample_00001_.png
Metadata path: output/pictures/sd15-local-sample_00001_.json
Format / mode: PNG / RGB
Width x height: 512x512
Prompt ID: cbe63212-8db1-4ce7-9925-d151089cf115
Result: API success and Pillow validation passed.
```

同じ仕組みを確認するため、ComfyUIの出力先を一時的にリポジトリ直下の`output/`へ変更し、画像とJSONサイドカーの生成、JSONの構文、Git ignoreを確認しました。

```text
Output path: output/pictures/sd15-local-sample-with-metadata_00001_.png
Metadata path: output/pictures/sd15-local-sample-with-metadata_00001_.json
Format / mode: PNG / RGB
Width x height: 512x512
Prompt ID: 963b7ac0-8d0c-48d8-9361-030bcfc318d5
Result: API success, Pillow validation, JSON validation, and git check-ignore passed.
```

分類後の画像実行も`sd15-local-pictures-test`で確認しました。

```text
Output path: output/pictures/sd15-local-pictures-test_00001_.png
Metadata path: output/pictures/sd15-local-pictures-test_00001_.json
Format / mode: PNG / RGB
Width x height: 512x512
Prompt ID: 037ee2e0-d704-41b7-a7d1-f33c3082e907
Result: API success, Pillow validation, JSON validation, and git check-ignore passed.
```

分類後のH3動画実行も`minimax-h3-local-videos-test`で確認しました。

```text
Output path: output/videos/minimax-h3-local-videos-test_00001_.mp4
Metadata path: output/videos/minimax-h3-local-videos-test_00001_.json
Video / audio: 608x352, 124 frames, 24 fps, H.264, AAC stereo, 32000 Hz
Prompt ID: b378bedc-e7a0-44e3-b79a-5dae20a84d62
Elapsed time: 16:34
Result: API success, PyAV validation, JSON validation, and git check-ignore passed.
```
