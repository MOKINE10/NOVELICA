# NOVELICAの開発方針

## コントリビューションの受付方針

NOVELICAは現在アルファ版です。このリポジトリではソースコードとサンプル作品を提供しています。開発は当面、メンテナーが進めます。外部からの不具合報告、機能提案、Pull Requestは受け付けていません。

## 変更を確認する

`tools/run_tests.sh` がテストをまとめて走らせます。今の作業ツリーのコピーで動かし、保存先も普段のNOVELICAと分けるので、作品やセーブデータは変わりません。Godot 4.6.1が `/Applications/Godot.app` にないときは、`GODOT` に実行ファイルを指定してください。

```sh
tools/run_tests.sh --quick game test_wait   # 作業中。名前に当てはまるものだけ。窓は開かない
tools/run_tests.sh --quick                  # コミット前
tools/run_tests.sh                          # 統合や配布の前。画面あり、Androidの描画方式、書き出しも含む
```

`--quick` では、画面が要る確認を省きます。描画、比率、動画、書き出しに触れたら、`--quick` を外してください。全部で10分ほどかかります。時間切れのテストと、Godotそのものが落ちたテストは、名前を表示して最後に1本ずつ走らせ直します。

テストを足すときは、次に沿ってください。

- 不具合を直したら、直す前は失敗し、直した後に通るテストを足します。
- 指の操作は `tests/helpers/Finger.gd` で、実際のタッチとして送ります。`pressed.emit()` は、上に何かが重なって押せない不具合を見逃します。
- 部品の内部の名前は `tests/helpers/Inside.gd` を通して使います。同じ内部の名前を2つ目のテストでも使うときは、ここへ加えます。

エディタや保存処理のテストには作品のコピーを使います。シーン保存でTXTも更新されることがあります。Bookの自動テストには、3つのSectionを持つ「プリン争奪戦」（Codex作）の `Examples/BookDemo.tscn` を想定するものがあります。手元の作品を上書きしないよう、テスト前にシーンの内容を確認してください。

CoreとGodotの境界については[アーキテクチャ](docs/ARCHITECTURE.md)を参照してください。

## 統合とバージョン更新

コミット、プッシュ、バージョン更新は、メンテナーの指示を受けて行います。

1. 作業ブランチ（`codex/…`、`claude/…` など）にコミットし、`git merge --no-ff` で `main` に統合します。
2. `main` をプッシュする前に、バージョンを上げるかメンテナーに確認します。機能や操作性の変更、保存形式の変更を含むときは、上げることを提案します。作品の編集や文書だけの変更なら、通常は上げません。
3. 上げる場合は、`project.godot`、`README.md`、`docs/README.md`、`export_presets.cfg` のバージョンを揃え（AndroidのVersion CodeとiOSのVersionは `alpha.N` のN。`tests/test_project_layout.gd` で確かめられます）、「NOVELICAのバージョンをvX.Y.Zに更新」という単独のコミットを `main` に作ります。アルファ版の間は `alpha.N` のNを一つ増やします。
4. そのコミットに説明付きのタグを付けます。1行目は名前、空行の後に前のタグからの変更概要を書きます。
5. `main` とタグを同時にプッシュし、GitHubと一致したことを確認します。

```sh
git log --oneline --no-merges <前のタグ>..HEAD
git tag -a vX.Y.Z -m "NOVELICA vX.Y.Z" -m "変更の概要"
git push --atomic origin main vX.Y.Z
git ls-remote --tags origin "vX.Y.Z*"
```

公開済みのタグは作り直さずに済むよう、プッシュ前に `git show vX.Y.Z` で説明と対象のコミットを確認してください。

## コードと素材の扱い

- NOVELICAのソースコードには[MIT License](LICENSE)が適用されます。
- イラスト・音声・フォント・シナリオなどを追加する場合は、権利者、出典、配布条件を確認してください。既存素材のライセンスを独自に変更しないでください。
- [NOVELICA Fg Asset License](LICENSE-FG.md) はChloroが指定した対象イラストに限ります。
