# AIエージェント実行手順

この文書は、このリポジトリを操作するAIエージェント向けの実行規約です。最上位の指示は `AGENTS.md` です。

## 作業前

1. `git status --short --branch`でユーザーの未コミット変更を確認する。
2. リポジトリ内と外部ランタイム候補を読み取り専用で調査する。
3. macOS、Apple Silicon、空き容量、Python、PyTorch/MPS、Ollamaを確認する。ComfyUIが必要なら`./scripts/status-comfyui.sh`も実行する。
4. 既存のComfyUI、モデル、uv環境を見つけたら、場所とバージョンを記録して再利用を優先する。
5. 100 GiB未満の空き容量でモデル追加を続行しない。

## 変更の順番

調査 → `mise trust`の確認 → `status-comfyui.sh`/`check-env.sh` → `capture-env.sh` → miseツール確認 → uv環境構築 → 最小変更 → 静的検証 → 起動検証 → モデルロード検証 → Smoke test → 記録、の順で進めます。大きなモデルの取得、依存関係の更新、上流パッチの適用を同じ操作に混ぜません。

## 実行してよいこと

- リポジトリ内のドキュメント、スクリプト、ワークフローを整備する。
- Git管理外の専用ランタイムへComfyUIを新規配置する。
- `mise`でPython/uvを選択し、`uv`で依存関係をインストールする。
- 明示的に依頼されたモデルを、容量と配置を確認してダウンロードする。
- Phase 3の画像モデルは`./scripts/download-image-model.sh`で1つだけ取得し、`./scripts/run-image.sh`で検証する。
- localhost限定でComfyUIを起動する。
- 専用ランタイムのComfyUIを`./scripts/stop-comfyui.sh`で停止する。
- `./scripts/capture-env.sh`で更新前後の診断記録を外部ランタイムへ保存する。

## 自動実行しないこと

- Ollamaの置換、削除、ユーザープロセスの停止。
- Ollamaや、パスとポートが一致しないComfyUIプロセスの停止。
- 既存モデル・出力・設定の削除や上書き。
- `sudo`、ファイアウォール変更、LAN公開。
- 起動時のモデルダウンロード。
- H3と画像生成の同時実行。
- `ops_bias_fp8.py`など上流コードの無記録編集。
- preferred構成からGGUFへの黙った切り替え。
- 手動キュー投入をfull generation verifiedとして報告すること。
- `mise.toml`に置くべき環境変数をスクリプトへ重複定義すること。

## 変更後の報告

各作業の最後に、変更ファイル、実行コマンド、mise/uv/Python/ComfyUIのバージョン、検証レベル、失敗・警告、上流パッチの有無、次の安全なアクションを報告します。動作未確認の項目は「未検証」と明記します。

## 将来のAPI連携

Smoke testと再起動後の再実行は完了し、`workflows/minimax-h3-smoke-test-api.json` をAPI形式の基準として固定しました。`scripts/run-h3.sh`がworkflowの一時コピーを作り、localhost APIへの投入、`node_errors`確認、完了待機、PyAVによる映像・音声検証まで実行します。外部から差し替えるパラメータは、prompt、seed、width、height、duration/frames、fps、steps、output prefixに限定して明文化し、Ollamaは構造化パラメータを作る役割に留めます。Ollama連携の実装はまだ開始しません。

通常のAPI実行は、ComfyUIをlocalhostで起動した状態で次のコマンドを使います。レスポンスの `node_errors` が空で、`/history/<prompt_id>` の `status_str` が `success` になり、出力検証が通るまで生成完了とは扱いません。

```bash
./scripts/run-h3.sh --output-prefix minimax-h3-api-automation
```

低レベルのAPIキュー投入が必要な場合だけ、次の形式を使います。

```bash
jq -n --slurpfile prompt workflows/minimax-h3-smoke-test-api.json \
  '{prompt: $prompt[0], client_id: "local-llm-h3-smoke-test"}' \
  | curl -fsS -X POST http://127.0.0.1:8188/prompt \
      -H 'Content-Type: application/json' --data-binary @-
```
