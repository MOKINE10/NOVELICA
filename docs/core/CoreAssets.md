# 素材参照とキャラクター設定

## 素材の扱い

Core は「どの素材を、いつ、どう表示するか」を決める。素材の取得方法と寿命は各プラットフォームが管理する。共通の素材管理 DB や寸法ファイルは要求しない。

| 担当 | 処理 |
| --- | --- |
| Core | 素材 ID、期待する種別、参照元、キャラのラベルと条件による行選択、時刻評価、配置計算 |
| Godot Adapter | ID とパスの対応、ファイル確認、型検査、Resource 変換、実寸の取得、Node への反映 |
| 各プラットフォーム | 素材の実体、キャッシュ、解放、先読み、非同期処理、独自の描画機能の選択 |

[CoreLayout](CoreLayout.md) はホストから受け取った論理ピクセル単位の `[幅, 高さ]` で計算する。Godot では画像は Texture の実寸を使い、General obj は指定した Capture Size を使う。General の内部構造やテクスチャの保存方法は Core が規定しない。

## TXT の素材 ID

`Core/Assets/AssetReference.gd` の `from_tag()` は `tag`、`asset_id`、`kind`、`source`、`line` を返す。識別にはタグと ID の組を使う。例えば `[Bg]room.day` と `[Img]room.day` は異なる素材を指せる。Core は ID の拡張子やディレクトリを解釈しない。

- `source = id` のときだけ Godot が ID を解決する。schema_version 1 の短い名前や明示した `res://` もそのまま渡せる。
- `empty` は表示をクリアする。素材の解決やロードは行わない。
- `detail` は `@detail` が指定した Blocks.json の元の素材を使う。参照元がなければ Core が行番号付きでエラーを返す。埋め込み Resource の実体は Godot 側が保持する。

### Godot での使い方

通常の Inspector と TXT 保存では素材のパスを使える。ホストから論理 ID を指定したい場合は、読込・書出しを行う `BookText` または `Scenario` のインスタンスで対応を登録する。

```gdscript
var text := preload("res://Runtime/Godot/Text/BookText.gd").new()
var registered := text.assets.bind_asset("Bg", "room.day", "res://Assets/Bg/classroom1.png")
if registered:
    var book := text.import_files(files)
    # このインスタンスで書き出すと対応する背景タグは [Bg]room.day になる。
```

`Runtime/Godot/Text/GodotAssets.gd` はタグごとに ID とパスを一対一で対応させる。競合した登録は false を返し、既存の対応を保持する。対応表はインスタンス内だけで有効で、保存ファイルには追加しない。別のインスタンスで独自 ID を読む場合はホストが対応を設定する。予約値の空文字列、`@detail`、明示的な `res://` は独自 ID に使えない。

登録がない場合は、`Bg/genkan.png` のような `Assets` から見た場所として読む。保存するときもこの書き方を使う。フォルダを省いた短い名前は、次の場所を基準にする。

| タグ | 短い名前の基準 | 種別 |
| --- | --- | --- |
| Video | `Video/` | video（OGV、MP4、WebM） |
| Img | `Img/` | texture |
| Bg | `Bg/` | texture |
| BM（内部名 bg_mask） | `Assets` の直下 | texture |
| Font | `Font/` | font |
| Scene | `res://Scenes/` | scene |

- 拡張子のない短い名前にはVideoで `.ogv`、その他はSceneを含めて `.png` を付ける。明示した res:// パスには付けない。
- 以前の `res://Resources/` のパスと短い名前は、`runtime_path()` が今の場所に読み替える。元の場所にファイルが残っていれば、そのまま使う。
- Scene 以外は正規化したパスが Assets 配下（または以前の Resources 配下）になることを確認する。登録時も同じ制約を適用する。
- `Runtime/Godot/Text/Scenario.gd` が実ファイルの存在と型を確認し、読込失敗時は元の TXT のファイル名と行番号を報告する。
- ID 登録の対象は TXT の素材タグ。詳細 JSON、Characters.json、tres、tscn はそれぞれの形式で保存する。詳細側に保存された Resource 参照は TXT で上書きされる場合も読み込める必要がある。JSONの素材の場所とキャラクターの型名は `Values.gd` が同じ規則で読み書きし、以前の書き方は次の保存で新しくなる。

## キャラクター DB

`BookManifest.parse()` は schema_version 1 の `characters` と併せて `catalog` を返す。`Core/Text/CharacterData.gd` はレコードの型を確認し、記載されたスクリプトを実行しない。外部 Resource の場合は Godot が復元してから `core_catalog(true)` で検証する。

- `Core/Assets/CharacterCatalog.gd` は CID ごとに既定値、キャラ名、base / ex / ac のラベル一覧と順序付きの候補行を持つ。各行の選択に必要なのはラベルと条件だけ。素材のフォルダや実パスは選択結果に含めない。
- `layers(rows, selection, variables)` はパーツごとに同名のラベルから、条件が空か空白だけ、または渡された変数で真になる最初の行を選び、0始まりの行番号を返す。式はRouteの条件と同じ `Formula` で評価し、読めない式の行は飛ばす。`names()` は選択に関わる変数名を返す。該当なしと `[clear]` は -1。行番号はその時点のプロフィール内だけで使い、永続 ID として保存しない。
- `Runtime/Godot/Block/Block.gd` が同じプロフィールの `material_at()` で行番号を素材に変換する。選択行の素材が空欄なら後続行に進まず非表示にする。`Runtime/Godot/Obj/NodeObjFg.gd` が透明画像を選び、DB 自体がない場合に限って旧パスを組み立てる。
- `Runtime/Godot/Character/CharacterDatabase.gd` の `material_paths()` が空欄を除いたパスを初出順にまとめる。Godot はインポート時に条件付きの行も含めて存在を確認する。
- 編集中の未入力行は行番号を保つ。同じ ID は最初のプロフィールを使う。取込時は空・重複 ID、空ラベルを拒否する。Book 固有 DB が優先され、通常の編集・再生では未指定時に共通 DB を使用する。

[Coreの目次](README.md) · [実装](../../Core/Assets/)
