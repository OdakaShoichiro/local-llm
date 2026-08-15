# トラブルシューティング

## 状態の区別

- **setup verified**: miseのツール、uv環境、依存関係、ComfyUI起動まで確認済み。
- **model loading verified**: 4つのH3モデルをロードできた。
- **workflow queued**: キュー投入またはAPI受付まで。生成完了ではない。
- **full generation verified**: 動画再生、映像属性、ステレオ音声、再起動後の再実行まで確認済み。

## 最初に保存する情報

```bash
./scripts/check-env.sh > /tmp/local-llm-env.txt
./scripts/status-comfyui.sh
./scripts/capture-env.sh
```

ComfyUI起動ログはmiseの`COMFYUI_LOG_FILE`へ追記されます。発生したワークフロー、seed、変更した設定も残します。ログを見ずにパッチやGGUFへ切り替えません。

## よくある症状

### MPSが利用できない

`mise which python`、`mise which uv`、uvが作成した環境のPythonで `torch.backends.mps.is_built()` と `is_available()` を確認します。macOS、Apple Silicon、PyTorchの組み合わせを記録し、ホストPythonを誤って使っていないか確認します。`--cpu`でSmoke testを通すことは、MPS成功の代替証明になりません。

### Python 3.14でカスタムノードが失敗する

ComfyUI本体は3.14を扱えますが、公式ドキュメントは3.13をより強く推奨しています。`mise.toml`の3.13.15を使い、`uv venv --python "$(mise which python)"`で環境を作ります。既存のuv環境を上書きせず、別のmise設定で比較します。HomebrewやシステムPythonを自動置換しません。

### Float8、INT8、`dequantize_int8_embedding`で停止する

1. Apple Siliconカスタムノードのcommitと起動ログを確認する。
2. H3公式ワークフローとモデル名が一致するか確認する。
3. 現行上流README/issueで既知問題を確認する。
4. `ASFP8_*`を強制する場合は、1変数ずつ変更し、結果を記録する。
5. `ops_bias_fp8.py`を編集する場合は、先に `docs/patches/` の記録を作る。

2026-08-11のM4 Pro Smoke testでは、INT8 Metal経路の自己検査不一致が出たが、ComfyUI標準INT8経路へ自動フォールバックし、生成は成功した。`ops_bias_fp8.py`を含むローカルパッチは適用していない。

### OOM、極端なメモリ圧力、処理停止

解像度、長さ、batch、stepsを増やさず、まずOllamaや他の大規模モデルがロードされていないか確認します。ユーザープロセスを自動終了しません。再試行前に出力とログを保存し、同じseedで条件を1つだけ変更します。

### 動画が黒い、壊れている、音声がない

モデル配置、video/audio VAEの選択、出力ファイルの再生、音声チャンネル数を個別に確認します。映像だけが生成できても、Phase 1の完了条件は満たしません。音声無効のテスト結果をステレオ音声成功と報告しません。

### モデルがComfyUIの選択欄に出ない

ファイル名と配置を確認し、モデルをコピーした後にComfyUIを再起動します。シンボリックリンクや別の `models` ディレクトリを使う場合は、最終的な参照先を記録します。

画像Smoke testのSD1.5チェックポイントは`ComfyUI/models/checkpoints/v1-5-pruned-emaonly-fp16.safetensors`に配置します。`./scripts/check-env.sh`の`configured image model`と、ComfyUIの`/object_info`で表示を確認してから`./scripts/run-image.sh`を実行します。

### H3と画像生成を同時に実行しない

H3と画像モデルは同じ64 GB unified memoryを共有します。`run-image.sh`はComfyUIキューが空でない場合に停止します。生成中のジョブを自動キャンセルせず、`./scripts/status-comfyui.sh`でキューを確認してから片方ずつ実行します。

### 生成物とプロンプトの対応を確認する

`run-image.sh`と`run-h3.sh`で生成したメディアには、同じベース名の`.json`サイドカーが付きます。JSONの`parameters.prompt`を正本として確認し、画像なら`negative_prompt`、画像・動画共通のseedや解像度、動画ならframes・fps、使用モデル、workflow、ComfyUIのprompt IDも参照できます。メディアだけを別名へ移動すると対応が分からなくなるため、移動・バックアップ時はJSONも一緒に扱います。ComfyUIのブラウザから手動生成した場合は自動作成されないため、必要に応じてworkflow JSONとプロンプトを別途保存します。

画像は`COMFYUI_OUTPUT_DIR/pictures/`、動画は`COMFYUI_OUTPUT_DIR/videos/`に保存されます。ComfyUI起動時の`COMFYUI_OUTPUT_DIR`はサブディレクトリを含めず、出力ルートを指定してください。

### ダウンロードが途中で止まる

`download-models.sh`を再実行します。Hugging Face CLIのキャッシュと一時ディレクトリを利用するため、最初からの再取得を避けます。既存の完全なモデルを削除してやり直しません。認証が必要な場合は、トークンをGitやログに出さず、Hugging Face CLIの通常のログイン・環境変数機構を使います。

このMacで公式MiniMax H3ファイルを取得した際、Xet転送が一時ファイルを増やさず待機する状態になったため、現在は `mise.toml` の `HF_HUB_DISABLE_XET=1` で標準HTTP転送を使います。これはモデル取得時の運用設定であり、ComfyUI本体へのパッチではありません。

### ComfyUIがLANに公開されている

`start-comfyui.sh`の既定値は `127.0.0.1:8188` です。LAN公開は明示的な判断と `ALLOW_LAN=1` が必要です。ファイアウォール変更や公開設定を自動実行しません。

## ロールバック

ComfyUI本体、uv環境、モデルはGitリポジトリ外に置きます。更新前に`./scripts/capture-env.sh`で`check-env`、API状態、`uv pip freeze`を保存し、ComfyUIとカスタムノードのcommitを別途記録します。更新後は`./scripts/status-comfyui.sh`、`./scripts/run-h3.sh`の順で確認します。失敗しても未知のディレクトリ、既存モデル、生成物、Ollamaを削除しません。
