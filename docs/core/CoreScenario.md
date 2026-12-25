# 台本の解析・合成・書き出し

## 台本の省略記法

- `[W …]` の `[Append]SameLine`、`[Append]NewLine` は、前の Block の文に続ける指定。TXT のみに保存し、省略すると `Off` に戻す。
- 動画の `[Skip]` は、`true`、`false`、または条件の式。内部では `skip`（Off／On／Condition）と `skip_condition` に分け、TXT のみに保存する。
- 末尾の `[Wait]1.5` は Block 内で1回まで。負数と非有限値を拒否して0.1秒単位に丸め、TXT のみに正の値を保存する。
- 簡易入力は Section 内で直近の Window 名を使う。初回は Main、登録が一つだけならその名前、未登録の Main は Layer 20 を使う。話者は Block ごとにリセットし、本文の途中の空行を保持する。明示的な未知の W はエラー。
- 次の保存で通常の W 形式に展開し、各 Segment と Block の直前に星印40個の区切り線を出力する。旧 TXT も読み込める。詳細は [TXT 保存・同期](../BookTextSync.md) を参照。

## 境界

| 実装 | 担当 |
| --- | --- |
| `Core/Text/ScenarioParser.gd` | 構文、型付きタグ、話者と本文、重複 ID / ラベルの検査。合成時に使う Layer・キャラ素材ラベルの検証と演出正規化規則 |
| `Core/Text/ScenarioComposer.gd` | 既定値と差分の合成、TXT タグ削除時の復帰、背景、Inspector 順、保存時の Window 既定値と詳細差分の抽出 |
| `Core/Text/ScenarioWriter.gd` | 既定値との差分、引用、本文エスケープ、演出と背景のタグを含む Section TXT 全文の生成 |
| `Core/Text/VariableFile.gd` | 変数の一覧とVariables.yamlの相互変換。行番号付きのエラーと、保存時のコメントの保持 |
| `Core/Text/Localization.gd`、`Core/Text/CsvText.gd` | [翻訳](../Translation.md)の検索、状態の判定、CSVとの突き合わせ |
| `Core/Text/InlineText.gd` | 表示時に、本文の変数、[装飾のタグ](../TextDecoration.md)、エスケープを、文字と装飾の組へ変換する。TXTと編集データには書いたままの文字列を残す |
| `Runtime/Godot/Text/Scenario.gd` | 既定値と詳細の型確認・値データ化、欠落 ID 発行、素材のロードと型確認、編集用 Node / Resource への復元 |
| `Runtime/Godot/Text/Values.gd` | JSON と Godot の値型・Resource の相互変換 |
| `Core/Text/BookManifest.gd` | Book.json の解析・組み立て、各 Section の TXT と Segment 設定・Block 詳細の対応付け |
| `Runtime/Godot/Text/BookText.gd` | 編集用 Node と値データの変換、ファイルの読込と保存、同期、競合保護 |

Core は文字列・数値・真偽値・null・配列・辞書で受け渡す。Color は RGBA、Vector2 は XY の配列を使う。素材のロード、ファイル I/O、Node / Resource の生成は行わない。HTML 色の解釈などには GDScript / Godot の値型ヘルパーを使う。

## 解析結果

`parse(text, file, windows = {})` は次の値データを返す。Section 自体の名前・ID・経路は Book.json 側にある。

```text
[
  { id: SegmentID, line: 行番号, blocks: [
    { id: BlockID, line: 行番号, wait: 末尾の秒数（任意）, items: [
      { kind: obj種別, label: ラベル, speaker: 話者,
        line: 開始行, operations: 型付き設定操作,
        text: 本文, close: {line: 終了行, operations: 終了側設定} },
      { kind: "background", line: 行番号,
        image: 素材参照文字列, operations: 背景設定操作 },
      ...
    ] },
    ...
  ]
]
```

`items` は元の記述順を保持する。操作には通常のプロパティ代入、素材参照、RGBA 色、Capture Size の成分、タグ群適用後の正規化がある。生のタグ文字列を復元側でもう一度解析せず、型の確定した値を適用する。

## 合成と書出し

`ScenarioComposer.compose_block(block, detail, context)` は解析済みの Block を受け取る。Godot 側は `Values.apply()` で JSON の型や素材を確認してから、次の値を渡す。後で TXT が上書きするプロパティにも型検査を行う。

- `context.defaults` は新規 BlockEntry の既定値。`context.windows` は Window 名ごとの静的プロパティ。`context.characters` は CID ごとの既定値と base / ex / ac のラベル一覧。
- `detail.objects` はラベルごとの詳細プロパティ。JSON にあるキーだけを渡し、省略と明示的な null を区別する。`detail.background` は背景の画像・マスク・時間・Softness・チャンネル。`detail.inspector_order` はラベル順。
- 素材は `asset_id` と参照元を持つ。既定値や詳細の埋め込み素材は Godot 側が保持し、Core は `origin` で参照元を区別する。TXT で指定した素材にはタグ、行番号、種別、参照方法を付ける。

まず Window 名または CID に応じて既定値を決め、詳細を重ねる。配置・Layer・Offset 等の TXT 管理項目は、タグを消したときに古い詳細値が復活しないよう、現在の既定値に戻してからタグを適用する。例えば `[T]0.16` は解析時の 0.16 から合成時に 0.2 になる。Bg 行の省略時は画像・マスク・時間をクリアし、Softness とチャンネルは保持する。

成功時は `{id, wait, objects, background, inspector_order}`、検証失敗時は `{error, line}` が返る。Inspector 順は残ったラベルを現在の obj インデックスに変換する。`ScenarioWriter.write(segments, context)` は各 Segment の `blocks` にこの形式を受け取り、W → Bg → O の順で改行終端の TXT を生成する。実際の保存では編集中の Node から同じ書出し用の値を取得する。

`ScenarioComposer.export_detail(data, windows)` は保存用にエンコードした obj を受け取る。未登録の Window 名では最初の Main Text の静的項目を `windows` に登録し、一致する静的項目を除いた詳細を返す。登録済みの既定値は上書きしない。

## 構文とエラー処理

- BOM / CRLF、JSON 引用、括弧を含むラベル・パス、本文の空行・前後空白・改行、行頭の `[/W]` とバックスラッシュのエスケープを保持する。
- W 開始・終了のタグを同じ重複検査対象とする。Fade / Slide / Quake / Window Fade、Bg、5種類の obj の記法を維持する。
- TXT に演出タグがなければ、詳細 JSON に古い Enabled 値があっても演出を有効に戻さない。Jitter は減衰なしなら無効。乱数列の一致は保証しない。
- `used_ids` は取込単位で共有し、別 Section を含む重複を拒否する。省略 ID は Core では空文字のまま返し、Godot 側が16桁のランダム ID を補完する。先に解析済みの明示 ID と補完済み ID を同じ登録簿で確認する。次の書出し・再読込で補完 ID を保持する。
- [CoreAssets](CoreAssets.md) で素材 ID、`@detail`、期待する素材種別を扱う。Godot 側は ID の解決、短い名前と拡張子の補完、Resources 配下の制約、実ファイルの存在確認、ロード、型の判定を行う。
- 埋め込みフォントの `[Font]@detail` は詳細側の元の Font を参照する。同名の Window に由来する埋め込み素材は Block 間で独立して復元する。
- 解析エラーでは部分的な解析結果を返さない。復元エラーでも生成途中の Node を破棄して空配列を返し、エディタの既存 Book へ部分適用しない。

ファイル名と1始まりの行番号を保持する。複数の不正がある場合は、Section の構文、Block 内の詳細と既定値の型確認、合成時の検証、TXT 素材の解決の順で最初のエラーを返す。

[Coreの目次](README.md) · [実装](../../Core/Text/)
