# NOVELICAへの貢献

不具合報告や提案はIssueへ、コードや文書の改善はPull Requestへお寄せください。

## 不具合を報告する

Godotのバージョン、OS、開いたシーン、操作手順、期待した結果と実際の結果をお知らせください。再生のずれは、発生したSegmentとBlock、再生開始位置、シーク操作の有無が分かると調査しやすくなります。再現用データには共有できる素材だけを使ってください。

## 変更を確認する

Godot 4.6.1でプロジェクトを開いて素材をインポートします。リポジトリのルートで、変更箇所に対応するテストを実行してください。次はGodotの実行ファイルが `godot` という名前でPATHにある場合の例です。

```sh
godot --headless --path . --script tests/test_block.gd
godot --headless --path . --script tests/test_book_text.gd
godot --headless --path . --script tests/test_ui.gd
godot --headless --path . --script tests/test_project_layout.gd
```

エディタや保存処理のテストには作品のコピーを使います。シーン保存でTXTも更新されることがあります。Bookの自動テストには、3つのSectionを持つ「プリン争奪戦」の `Examples/BookDemo.tscn` を想定するものがあります。手元の作品を上書きしないよう、テスト前にシーンの内容を確認してください。

Pull Requestには、変更の目的、既存の作品・保存形式への影響、確認した操作やテスト、未確認の点を記載してください。現行の実装と今後の計画については[アーキテクチャ](docs/ARCHITECTURE.md)を参照してください。

## コードと素材の扱い

- 外部から提供するソースコードは原則として[MIT License](LICENSE)での提供をお願いします。第三者のコードを含む場合は出典と利用条件を明示してください。
- イラスト・音声・フォント・シナリオなどを追加する場合は、権利者、出典、配布条件を確認してください。既存素材のライセンスを独自に変更しないでください。
- [NOVELICA Fg Asset License](LICENSE-FG.md) はChloroが指定した対象イラストに限ります。投稿された素材に自動適用されるものではありません。
