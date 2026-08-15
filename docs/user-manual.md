# ユーザーマニュアル

このマニュアルでは、ユーザーが文章プロンプトを指定して、画像またはMiniMax H3動画をローカル生成する方法を説明します。

ComfyUIの画面を手作業で操作する代わりに、リポジトリの実行スクリプトからlocalhostのComfyUI APIへ投入します。生成後は、メディアの検証とプロンプト記録用JSONの保存まで自動で行われます。

## 1. 事前確認

リポジトリのルートで実行します。

```bash
cd /Users/odakashoichiro/ws/odakashoichiro/local-llm
./scripts/check-env.sh
./scripts/status-comfyui.sh
```

次を確認してください。

- ComfyUIが`127.0.0.1:8188`で起動している
- MPSが利用可能になっている
- キューが空になっている
- H3生成時はOllamaや他の大きなモデルをロードしていない

ComfyUIが起動していない場合は、次のコマンドを実行します。

```bash
COMFYUI_OUTPUT_DIR="$PWD/output" ./scripts/start-comfyui.sh
```

このマニュアルでは、生成物をリポジトリ直下のGit ignore対象`output/`へ保存します。画像・動画を外部ランタイムへ保存する場合は、`COMFYUI_OUTPUT_DIR`を指定せずにComfyUIと実行スクリプトを起動してください。

重要: ComfyUI起動時と生成時には、同じ`COMFYUI_OUTPUT_DIR`を指定してください。サブディレクトリはスクリプトが自動付与するため、ここでは出力ルートだけを指定します。

## 2. 画像を生成する

`--prompt`に自然言語で画像の内容を指定します。`--negative-prompt`には避けたい要素を指定します。

```bash
COMFYUI_OUTPUT_DIR="$PWD/output" ./scripts/run-image.sh \
  --prompt "A small red paper kite resting on a quiet seaside pier at dawn, soft natural light, realistic texture, calm ocean, cinematic composition." \
  --negative-prompt "blurry, low quality, distorted, text, logo, watermark" \
  --seed 42 \
  --output-prefix seaside-kite
```

生成物は次の場所に保存されます。

```text
output/pictures/seaside-kite_00001_.png
output/pictures/seaside-kite_00001_.json
```

画像の既定値は次のとおりです。

- 512×512
- 12 steps
- CFG 7.0
- batch size 1
- seed 42

必要な場合だけ、`--width`、`--height`、`--steps`、`--cfg`、`--seed`を変更します。最初は既定値のまま実行してください。

## 3. MiniMax H3動画を生成する

H3では、映像の内容と音声の内容を同じ`--prompt`に記述します。音声を生成したい場合は、`Audio:`に続けて環境音や効果音を明記してください。

```bash
COMFYUI_OUTPUT_DIR="$PWD/output" ./scripts/run-h3.sh \
  --prompt "A small red paper kite lifts from a quiet seaside pier at dawn, tugged by a gentle coastal breeze. Slow cinematic camera pan, natural daylight, realistic texture, subtle motion in the water and clouds. Audio: gentle waves, light wind, distant seabirds, and a soft wooden creak from the pier. No text, logos, subtitles, or watermark." \
  --frames 124 \
  --fps 24 \
  --steps 10 \
  --seed 42 \
  --output-prefix seaside-kite-video
```

生成物は次の場所に保存されます。

```text
output/videos/seaside-kite-video_00001_.mp4
output/videos/seaside-kite-video_00001_.json
```

標準Smoke testの設定は次のとおりです。

- 608×352
- 124 frames（約5.17秒）
- 24 fps
- 10 steps
- stereo audio
- batch size 1

`--duration`を使って秒数を指定することもできます。`--duration`と`--frames`は同時に指定できません。H3では互換性のあるフレーム数へ変換されるため、再現性を優先する場合は`--frames 124`を使ってください。

## 4. プロンプトの変更例

画像と動画のプロンプトは、コマンドごとに差し替えられます。workflow JSONを直接編集する必要はありません。

### 画像

```bash
COMFYUI_OUTPUT_DIR="$PWD/output" ./scripts/run-image.sh \
  --prompt "A cozy wooden cabin in a snowy forest at blue hour, warm light from the windows, cinematic photograph." \
  --negative-prompt "blurry, text, logo, watermark" \
  --output-prefix snowy-cabin
```

### 動画と音声

```bash
COMFYUI_OUTPUT_DIR="$PWD/output" ./scripts/run-h3.sh \
  --prompt "A slow tracking shot through a quiet bamboo forest after rain. Leaves move gently in the breeze. Audio: soft rain drops, distant birds, and subtle wind. No text or watermark." \
  --output-prefix bamboo-forest
```

`--output-prefix`には、英数字、`.`、`_`、`-`だけを使用してください。スラッシュは指定せず、`pictures/`と`videos/`はスクリプトに任せます。

## 5. 生成中・生成後の確認

生成中は別のComfyUIジョブを投入せず、状態を確認します。

```bash
./scripts/status-comfyui.sh
```

実行スクリプトは次を自動で行います。

- ComfyUI APIへworkflowを投入
- `prompt_id`を取得
- 完了まで待機
- 画像をPillowで検証
- 動画をPyAVで検証
- 動画の映像・音声ストリーム、ステレオ、サンプルレートを検証
- メディアと同名のJSONサイドカーを保存

JSONには、実際に使ったprompt、seed、サイズ、steps、workflow、モデル名、ComfyUIの`prompt_id`が記録されます。promptを確認するには、次のようにします。

```bash
jq -r '.parameters.prompt' output/pictures/seaside-kite_00001_.json
jq -r '.parameters.prompt' output/videos/seaside-kite-video_00001_.json
```

## 6. ComfyUIを停止する

生成完了後、ComfyUIが不要なら対象のComfyUIプロセスだけを停止できます。

```bash
./scripts/stop-comfyui.sh
```

ユーザープロセスやOllamaは停止しません。

## 7. よくある問題

### `ComfyUI is not reachable`

ComfyUIを起動してから再実行します。

```bash
COMFYUI_OUTPUT_DIR="$PWD/output" ./scripts/start-comfyui.sh
```

### `queue is not empty`

別の生成が実行中です。完了を待つか、状態を確認してから再実行してください。

```bash
./scripts/status-comfyui.sh
```

### メモリ不足、極端に遅い

H3と画像生成は64 GB unified memoryを共有します。Ollamaの大きなモデルをアンロードし、画像生成とH3生成を同時に実行しないでください。最初は解像度、duration、frames、steps、batch sizeを増やさないでください。

### 動画に音声がない、または壊れている

`run-h3.sh`は音声ストリームとステレオ音声を自動検証します。失敗した場合は、同じseedで条件を一度に1つだけ変更し、ComfyUIログを確認してください。

## 8. ブラウザから手動生成する場合

ComfyUIのブラウザ画面から直接生成することもできますが、その場合はJSONサイドカーが自動作成されません。プロンプトとworkflowを再現可能な形で残したい場合は、原則として`run-image.sh`または`run-h3.sh`を使ってください。
