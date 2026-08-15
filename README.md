# local-llm

Apple Silicon Mac上で、Ollamaとは独立したComfyUI環境を再現可能に構築し、MiniMax H3で動画とステレオ音声をローカル生成するための管理リポジトリです。

## 現在地

2026-08-15時点で、Phase 1の環境構築、Phase 2の運用・診断整備、Phase 3の画像Smoke testまで完了しています。実機の状態は次のとおりです。

- Mac mini、Apple M4 Pro、64 GB unified memory
- macOS 26.6.1
- 空き容量 約117.8 GiB（SD1.5配置・画像検証後、2026-08-15確認）
- mise 2026.8.3でプロジェクト用Python 3.13.15とuv 0.12.3を管理
- ホストPython 3.14.6（プロジェクト環境には使用しない）
- uv環境にPyTorch 2.13.0、MPS available=True
- Ollama 0.32.6（現在ロード中のモデルなし）
- ComfyUI 0.31.0（commit `62b3c94b`）を外部ランタイムに配置
- ComfyUI-AppleSilicon-FP8（commit `911294c`）を読込確認
- 公式MiniMax H3 4モデルを配置済み。608x352 / 124 frames / 24fps / stereo AACのMP4を2回生成
- `scripts/run-h3.sh`でAPI投入、完了待機、PyAVによる映像・音声検証まで自動化済み
- 公式Comfy-Org SD1.5 FP16チェックポイントを追加済み。512x512 RGB PNGの生成をMPSで検証済み

生成結果の詳細は [docs/environment.md](docs/environment.md) に記録しています。

## 構築計画

1. 実機・空き容量・Ollama・既存インストールを再確認する。
2. `mise`でPython 3.13.15とuv 0.12.3を揃え、`uv`でGit管理外のComfyUI用Python環境を作る。既存ディレクトリは上書きしない。
3. ComfyUIの依存関係と、Apple Silicon用 `ComfyUI-AppleSilicon-FP8` を導入する。既知のローカルパッチはまだ適用しない。
4. 空き容量を再確認してから、公式ComfyUI配布元のMiniMax H3モデル4ファイルを明示的にダウンロードする。
5. 公式T2Vワークフローを基に、608x352、約5秒、24 fps、10 steps、batch 1のSmoke testを実行する。
6. 動画再生、寸法、長さ、ステレオ音声、生成時間、メモリ圧力、seed、バージョンを `docs/environment.md` に記録する。
7. API実行、完了待機、出力検証、再起動後の再実行まで自動化・確認済み。
8. 画像モデルを1つだけ追加し、512x512の画像Smoke testを確認済み。Ollama連携は次フェーズです。

詳細な今後の計画は [PLANS.md](PLANS.md)、構築計画は [docs/setup-plan.md](docs/setup-plan.md)、障害対応は [docs/troubleshooting.md](docs/troubleshooting.md)、AIエージェントの実行規約は [docs/agent-runbook.md](docs/agent-runbook.md) を参照してください。

ユーザーがプロンプトを指定して生成する手順は [docs/user-manual.md](docs/user-manual.md) を参照してください。

## 使い方

以下のコマンドは、モデルのダウンロード以外は外部ランタイムを変更します。初回は必ず順に実行し、各段階の出力を確認してください。スクリプトは内部で `mise env` を読み込むため、シェルの初期化ファイルを変更しなくてもプロジェクト設定を使います。

```bash
mise trust -C . -y  # 初回のみ。mise.tomlをこのリポジトリで有効化
mise install python uv --locked
./scripts/check-env.sh
./scripts/setup.sh
./scripts/check-env.sh
./scripts/download-models.sh
./scripts/check-env.sh
./scripts/start-comfyui.sh
```

`setup.sh` はモデルをダウンロードしません。`download-models.sh` は明示的に実行した場合だけ約40 GiB以上のモデルを取得します。デフォルトではComfyUIを `127.0.0.1:8188` にのみバインドします。

API形式で同じSmoke testを実行する場合は `workflows/minimax-h3-smoke-test-api.json` を使います。生成済みメディアはGit管理外の外部ランタイムに保存されます。

ComfyUI起動後、API投入から生成完了・動画とステレオ音声の検証までを一括実行するには次を使います。元のworkflow JSONは変更されません。

```bash
./scripts/run-h3.sh --output-prefix minimax-h3-api-automation
```

`--prompt`、`--seed`、`--width`、`--height`、`--duration`、`--frames`、`--fps`、`--steps`でパラメータを差し替えられます。H3の標準Smoke testを再現する場合はオプションを省略してください。

画像モデルは`download-image-model.sh`を明示的に実行して取得します。取得後にComfyUIを再起動し、次のコマンドで512x512画像のAPI投入からPillow検証まで実行できます。

```bash
./scripts/download-image-model.sh
./scripts/stop-comfyui.sh
./scripts/start-comfyui.sh
./scripts/run-image.sh --output-prefix sd15-api-smoke-test
```

`run-image.sh`と`run-h3.sh`は、生成メディアと同じベース名のJSONサイドカーも保存します。画像は`COMFYUI_OUTPUT_DIR/pictures/`、動画は`COMFYUI_OUTPUT_DIR/videos/`へ保存されます。画像ではprompt、negative prompt、seed、解像度、steps、CFG、checkpoint、workflow、ComfyUIのprompt IDを、動画ではprompt、seed、解像度、frames、fps、steps、4つのH3モデル名、workflow、prompt IDを記録します。例えば、`pictures/sample_00001_.png`には`pictures/sample_00001_.json`が対応します。

## 運用・診断

```bash
./scripts/start-comfyui.sh   # foreground起動。ログはmiseのCOMFYUI_LOG_FILEへ追記
./scripts/status-comfyui.sh  # API、MPS、キュー、容量、メモリ、Ollama、ログを確認
./scripts/stop-comfyui.sh    # 対象ComfyUIだけにTERM。SIGKILLは使わない
./scripts/capture-env.sh     # check-env、status、uv pip freezeを外部reportsへ保存
```

ComfyUI、PyTorch、AppleSilicon-FP8を更新する前後には`capture-env.sh`を実行し、更新後に`run-h3.sh`でSmoke testを再実行します。モデル、生成物、Ollamaのプロセスは診断・停止スクリプトから削除・停止しません。

リポジトリ直下のignore対象`output/`へ一時的にサンプルを出す場合は、ComfyUIと実行スクリプトの両方へ同じ出力先を渡します。通常運用の出力先は外部ランタイムのままです。

```bash
COMFYUI_OUTPUT_DIR="$PWD/output" ./scripts/start-comfyui.sh
COMFYUI_OUTPUT_DIR="$PWD/output" ./scripts/run-image.sh --output-prefix sd15-local-sample
# 動画の場合は output/videos/ へ保存
COMFYUI_OUTPUT_DIR="$PWD/output" ./scripts/run-h3.sh --output-prefix minimax-h3-local-sample
```

この場合、画像は`output/pictures/`、動画は`output/videos/`に同名JSONとセットで生成されます。`output/`はGit管理外なので、生成メディアとプロンプト記録をセットでローカルに保持できます。通常運用へ戻す場合はComfyUIを停止して、`./scripts/start-comfyui.sh`を引数なしで再起動します。

既定の `LOCAL_GEN_AI_ROOT` はmiseの `{{config_root}}` から計算される、このリポジトリの隣の `local-generative-ai-runtime` です。AGENTS.mdの推奨レイアウトを使う場合は、`mise.local.toml.example`を `mise.local.toml` にコピーしてパスを管理します。実機固有の環境変数をシェルコマンドへ直書きしません。

## 管理対象と除外対象

Gitには `mise.toml`、`mise.lock`、スクリプト、ドキュメント、設定例、ワークフローを登録します。モデル重み、uvが作成するPython環境、ComfyUI本体、キャッシュ、生成メディア、Ollamaのモデルストレージ、資格情報は登録しません。詳細な除外規則は [.gitignore](.gitignore) にあります。

`workflows/minimax-h3-smoke-test.json` は公式T2VテンプレートをベースにしたSmoke test用のスナップショットです。ComfyUI本体やテンプレートの更新でスキーマが変わった場合は、公式テンプレートを再取得し、差分と検証結果を記録してください。

## 重要な安全方針

- Ollamaを置き換えず、ComfyUIと分離する。
- 既存のモデル、出力、設定を削除・上書きしない。
- `sudo`、LAN公開、ファイアウォール変更、ユーザープロセスの終了を自動実行しない。
- MPSやFP8で失敗しても、既知パッチやGGUFへ黙って切り替えない。まずバージョンとログを記録する。
- `setup verified`、`model loading verified`、`workflow queued`、`full generation verified` を混同しない。
