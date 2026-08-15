# MiniMax H3 環境構築計画

## 目的と完了条件

Apple M4 Pro、64 GB unified memoryのMac miniで、ComfyUIからMiniMax H3を使い、約5秒の動画とステレオ音声を生成する。Phase 1の完了条件は、次の全項目を実際に検証して記録できることです。

- ComfyUIが致命的エラーなしで起動する。
- PyTorchのMPSが利用可能である。
- H3のdiffusion model、text encoder、video VAE、audio VAEが読み込める。
- 608x352、約5秒、24 fps、10 steps、batch 1の生成が完了する。
- 出力動画が再生でき、ステレオ音声が含まれる。
- 回復不能なOOMが発生しない。
- ComfyUI再起動後にも同じワークフローを再実行できる。

## フェーズとゲート

| Phase | 作業 | 完了ゲート | ロールバック方針 |
|---|---|---|---|
| 0 | 実機・容量・既存サービスの調査 | `check-env.sh`の記録がある | 読み取り専用。変更なし |
| 1 | `mise trust`、miseのツール導入、uv環境、ComfyUI本体 | `mise`のPython/uv、ComfyUIのcommit、Torch、MPSを報告できる | Git commitとuv環境を残し、既存環境を触らない |
| 2 | ComfyUI依存関係とApple Siliconカスタムノード | 起動ログとカスタムノードcommitを確認 | カスタムノードの追加だけを戻せる。ComfyUI本体を上書きしない |
| 3 | 公式H3モデルの取得 | 4ファイルの存在・サイズ・ダウンロード完了を確認 | 不完全な一時ファイルだけを対象に再開。既存モデルを削除しない |
| 4 | 公式T2VテンプレートのSmoke test化 | JSONをComfyUIで開け、モデル名が一致する | 公式テンプレートとの差分を戻す |
| 5 | Conservative Smoke test | 動画・音声・再起動後の再実行を確認 | 解像度・長さ・batchを増やさない |
| 6 | 環境固定と記録 | `docs/environment.md`が埋まる | `mise.toml`/`mise.lock`、成功時点のcommit、`uv pip freeze`を保存 |
| 7 | API試験・Ollama連携 | Phase 5/6完了後のみ着手 | ComfyUI APIとOllamaを疎結合に保つ |

## 初期設定

H3の動画フレームはモデルのブロック制約に合わせて丸められます。5秒を24 fpsで入力した場合、公式テンプレートの式では124フレーム（約5.17秒）になるため、「約5秒」として扱います。

| 項目 | 初期値 |
|---|---:|
| 幅 | 608 |
| 高さ | 352 |
| 長さ | 約5秒（有効フレーム数はワークフローに従う） |
| フレームレート | 24 fps |
| steps | 10 |
| batch | 1 |
| audio | 有効 |
| seed | 固定値を1回目に記録 |
| bind | 127.0.0.1:8188 |

## モデル構成

初回は公式の品質優先構成を使用します。GGUFは診断用の明示的なフォールバックであり、INT8/NVFP4構成の代替として自動選択しません。

| ComfyUI配置 | ファイル |
|---|---|
| `models/diffusion_models/` | `minimax_h3_fl2va_pruned_int8_convrot.safetensors` |
| `models/text_encoders/` | `qwen3vl_32b_minimax_h3_nvfp4_awq.safetensors` |
| `models/vae/` | `minimax_h3_video_vae_fp16.safetensors` |
| `models/vae/` | `minimax_h3_audio_vae_fp32.safetensors` |

公式のComfyUI向け配布元は `Comfy-Org/MiniMax-H3` です。実際のダウンロードは `scripts/download-models.sh` に限定し、アプリ起動時には行いません。

現時点では、ComfyUI本体とカスタムノードのrequirements.txtを入力として `uv pip install` する方針です。PyTorch/MPSとカスタムノードの組み合わせを実際に通す前に、未検証の `uv.lock` を固定しません。成功後に `uv pip freeze` とComfyUI・ノードのcommitを保存し、必要なら次の更新でロックファイル化します。

## Apple Silicon互換性の扱い

`ComfyUI-AppleSilicon-FP8` はPhase 2で導入候補とします。現行READMEでは互換レイヤーはM1〜M4でも自動判定で動作し、重いMetalネイティブ行列カーネルは主にM5の能力検出後に有効になる設計です。そのため、`ASFP8_INT8_EXT`、`ASFP8_FP8_EXT`、`ASFP8_FP8_NATIVE`を初期設定で強制しません。Pythonのバージョン、uv、ComfyUI依存関係、起動用環境変数は `mise.toml` を基準にします。

MPSで失敗した場合の順序は次のとおりです。

1. ComfyUI、PyTorch、カスタムノードのcommitと起動ログを保存する。
2. 現行の公式ドキュメント・README・issueを確認する。
3. 変数を1つずつ変更して再現性を確認する。
4. `ops_bias_fp8.py`などを編集する前に、上流修正の有無を確認する。
5. どうしても必要な場合だけ、`docs/patches/`に対象commit、エラー全文、変更理由、削除方法を記録する。

## メモリと容量

64 GB unified memoryでは、H3生成中にOllamaや別の大規模画像モデルを同時実行しません。Ollamaのモデルを自動停止・削除することはせず、必要ならユーザーが安全に停止するコマンドを提示します。空き容量が100 GiB未満の場合、モデル追加を止めて警告します。

## Phase 5の実行記録

生成実行後、少なくとも次を記録します。

- 実行日時、mise version、mise管理Python、uv、ComfyUI commit、PyTorch、torchvision、torchaudio
- Apple Siliconカスタムノードcommitと環境変数
- seed、steps、幅、高さ、フレーム数、fps、実測時間
- 出力ファイル、再生確認、音声チャンネル数、音声サンプルレート
- Activity Monitor等で観測したメモリ圧力
- `uv pip freeze`、エラー、警告、適用した変更

## Phase 1実績（2026-08-11）

- mise 2026.8.3、Python 3.13.15、uv 0.12.3を導入・固定した。
- ComfyUI `62b3c94b`、ComfyUI-AppleSilicon-FP8 `911294c`を外部ランタイムへ導入した。
- 公式INT8/NVFP4モデル4ファイル（合計約42.5GB）を配置した。
- `PYTORCH_ENABLE_MPS_FALLBACK=1` と `HF_HUB_DISABLE_XET=1` をmiseで管理した。ASFP8_*強制設定は不要だった。
- API用Smoke testを2回実行し、2回目はComfyUI再起動後に成功した。
- 実測結果は608x352、124 frames、24fps、約5.17秒、10 steps、seed 42、ステレオAAC（2ch/32kHz）で、PyAVによる映像・音声デコードを確認した。
- 生成本体は1回目17分11秒、再起動後の2回目16分50秒だった。AppleSilicon-FP8のINT8自己検査不一致時はComfyUI標準INT8経路へフォールバックしたが、ローカルパッチは適用していない。

`scripts/run-h3.sh`でAPIワークフローのパラメータ差し替え、完了待機、PyAVによる映像・音声検証まで自動化済みです。`status-comfyui.sh`、`stop-comfyui.sh`、`capture-env.sh`で運用・診断・更新前後の記録手順も整備済みです。画像モデルは`Comfy-Org/stable-diffusion-v1-5-archive`のFP16単一チェックポイントを追加し、`run-image.sh`で512x512 PNGを検証済みです。次のフェーズはOllamaからComfyUIへの疎結合連携です。詳細な順序は`PLANS.md`を参照してください。
