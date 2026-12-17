# Book.jsonと階層の対応付け

## 読込

1. `paths(text, file)` で Book.json を読み、固定ファイルと各 Section の TXT の相対パスを列挙する。絶対パス、親ディレクトリ参照、同一パスの重複を拒否する。Section ID を使ったファイル名も受け付ける。
2. Godot 側の `Runtime/Godot/Text/BookText.gd` が実ファイルを読み、相対パスをキーとする辞書を `parse(files, folder)` に渡す。Core はスキーマ、Block 詳細と Window 既定値の構造、Section 名と ID を検証し、各 TXT を `ScenarioParser` で解析する。
3. `parse_section()` は TXT の各 Segment に設定を、各 Block に詳細を添付する。単独の `Scenario.parse()` でもこの処理を使う。全 Section の解析後、再生側と共通の `BookModel.validate_routes()` が First / Next の参照先を確認する。
4. [CharacterData と CharacterCatalog](CoreAssets.md) が Characters.json から CID 別の設定と素材の選択候補を作る。実ファイルの一覧と存在確認は Godot が担当する。外部 DB はホスト側で読み込んでから同じ値形式に変換する。
5. Godot 側は `Values` でプロパティを型検査し、キャラ DB、Book、Section、Segment、Block、UI を復元する。obj と背景の合成は [ScenarioComposer](CoreScenario.md) が担当する。

`parse()` の返り値は次の構造を持つ。JSON 内の Resource 表現はこの時点ではエンコードされた値のまま扱う。

```text
book, windows, characters, catalog, used_ids
sections[]
  name, properties, next_section_id, scenario, source, end_line
  segments[]
    id, line, properties
    blocks[]
      id, line, wait（任意）, items[], detail
```

| 対象 | 順序と対応付け |
| --- | --- |
| Section | Book.json の sections 配列順。scenario が TXT を指定し、first_section_id と next_section_id が進行経路を指定する |
| Segment | TXT の記述順。所属 Section の segments 辞書で ID を引く。設定内の segment_id は取り除き、TXT の ID を使用する |
| Block | TXT の記述順。Book 全体の Direction/Blocks.json で ID を引く。別 Section に移動しても同じ ID なら詳細が残る |
| obj | Block 詳細内のラベルで照合。Inspector 表示順もラベルから復元する |

TXT に登場しない Segment 設定と Block 詳細は階層に追加しない。設定のない ID には空の辞書を渡す。ID を省略した Segment・Block も空キーの設定を使わない。Book 全体で明示 ID を登録し、Godot 側はこの登録簿との衝突を避けて省略 ID を発行する。

解析失敗時は空辞書と `error` を返す。TXT エラーにはファイル名・行番号が付く。全 Section の構造検査が Godot の復元に先行するため、複数の問題があるときは先に報告するエラーが変わる場合がある。直接の `import_files()` にもファイル読込時と同じパス検査を適用する。参照先の Segment 設定が辞書でない場合も復元前にエラーを返す。

## 書出し

`build(book, sections)` は ID 補完済みのプロパティと順序付き階層を受け取り、Book.json 用の `manifest` と Direction/Blocks.json 用の `details` を返す。ID 重複と大文字小文字を区別しない TXT ファイル名の衝突を検査する。Section 名から `<Section名>.txt` を作り、Book.json と同じ階層を指す相対パスを返す。`Scenario/` 配下からも読み込める。Godot 側が TXT・JSON の文字列と UI.tscn をまとめ、保存前検証、外部変更検知、一時ファイル経由の置換・復旧を行う。

[Coreの目次](README.md) · [実装](../../Core/Text/)
