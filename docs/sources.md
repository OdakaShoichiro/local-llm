# 上流ソースと確認記録

2026-08-11に、環境構築計画の根拠として一次ソースを確認しました。MiniMax H3、ComfyUI、PyTorch、Apple Silicon用カスタムノードは更新が速いため、互換性問題に対処する前に再確認します。

## 公式・一次ソース

- [mise configuration](https://mise.jdx.dev/configuration.html) — `mise.toml`、`mise.local.toml`、環境変数の優先順位。
- [mise config environments](https://mise.jdx.dev/configuration/environments.html) — ローカル設定ファイルとtrustの扱い。
- [ComfyUI repository](https://github.com/Comfy-Org/ComfyUI) — 本体。Apple Siliconの手動インストールとPython互換性の案内。
- [ComfyUI system requirements](https://docs.comfy.org/installation/system_requirements) — Apple Silicon、Python 3.13推奨、Python 3.14の注意事項。
- [ComfyUI models guide](https://docs.comfy.org/development/core-concepts/models) — モデル配置と追加モデルパス。
- [Comfy-Org/MiniMax-H3](https://huggingface.co/Comfy-Org/MiniMax-H3) — ComfyUI向けに再パッケージされたH3モデルと配置。
- [Comfy-Org/stable-diffusion-v1-5-archive](https://huggingface.co/Comfy-Org/stable-diffusion-v1-5-archive) — Phase 3で追加した、ComfyUI向けSD1.5 FP16単一チェックポイント。ライセンスはモデルカードを確認する。
- [MiniMaxAI/MiniMax-H3](https://huggingface.co/MiniMaxAI/MiniMax-H3) — MiniMaxの原モデル・ライセンス・プロンプト資料。
- [Official H3 T2V workflow](https://github.com/Comfy-Org/workflow_templates/blob/main/templates/video_minimax_h3_t2v.json) — Smoke testのベース。
- [Official H3 I2V workflow](https://github.com/Comfy-Org/workflow_templates/blob/main/templates/video_minimax_h3_i2v.json) — Phase 1後のI2V候補。
- [ComfyUI-AppleSilicon-FP8](https://github.com/pawel-mazurkiewicz/ComfyUI-AppleSilicon-FP8) — Apple SiliconのFP8/INT8互換レイヤー。M4では能力検出に従い、ネイティブ拡張を強制しない。
- [PyTorch MPS backend](https://docs.pytorch.org/docs/stable/notes/mps.html) — MPS可用性確認。
- [PyTorch MPS environment variables](https://docs.pytorch.org/docs/stable/mps_environment_variables.html) — `PYTORCH_ENABLE_MPS_FALLBACK`の意味。

## このリポジトリで採用した判断

- PythonはComfyUI公式の推奨に合わせ、`mise.toml`で3.13.15を選ぶ。
- uvは`mise.toml`で0.12.3を選び、ComfyUIとカスタムノードの依存関係を`uv pip`で専用環境へ入れる。
- `PYTORCH_ENABLE_MPS_FALLBACK=1`、localhost bind、モデル配布元などの安定した実行環境変数は`mise.toml`で管理する。
- `ASFP8_*`の強制値や`ops_bias_fp8.py`の修正は初期設定へ入れない。
- H3のGGUFはpreferred構成が失敗した場合の診断用であり、切り替え時に理由を記録する。
- 画像モデルはまず単一ファイルで容量とMPS互換性を優先し、SD1.5を画像Smoke test用に1つだけ導入する。高品質モデルの追加は別の計画で容量・メモリを再確認する。
