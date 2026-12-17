# NOVELICAの開発方針

## コントリビューションの受付方針

NOVELICAは現在アルファ版です。このリポジトリではソースコードとサンプル作品を提供しています。開発は当面、メンテナーが進めます。外部からの不具合報告、機能提案、Pull Requestは受け付けていません。

## 変更を確認する

Godot 4.6.1でプロジェクトを開いて素材をインポートします。リポジトリのルートで、変更箇所に対応するテストを実行してください。次はGodotの実行ファイルが `godot` という名前でPATHにある場合の例です。

```sh
godot --headless --path . --script tests/test_core_block.gd
godot --headless --path . --script tests/test_core_scenario.gd
godot --headless --path . --script tests/test_core_ui.gd
godot --headless --path . --script tests/test_project_layout.gd
```

エディタや保存処理のテストには作品のコピーを使います。シーン保存でTXTも更新されることがあります。Bookの自動テストには、3つのSectionを持つ「プリン争奪戦」（Codex作）の `Examples/BookDemo.tscn` を想定するものがあります。手元の作品を上書きしないよう、テスト前にシーンの内容を確認してください。

CoreとGodotの境界については[アーキテクチャ](docs/ARCHITECTURE.md)を参照してください。

## コードと素材の扱い

- NOVELICAのソースコードには[MIT License](LICENSE)が適用されます。
- イラスト・音声・フォント・シナリオなどを追加する場合は、権利者、出典、配布条件を確認してください。既存素材のライセンスを独自に変更しないでください。
- [NOVELICA Fg Asset License](LICENSE-FG.md) はChloroが指定した対象イラストに限ります。
