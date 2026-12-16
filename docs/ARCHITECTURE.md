# NOVELICAのアーキテクチャ

この非Core版では、Godot 4のノードとGDScriptが進行の判断、演出の計算、表示を担当する。

## 作品の構造

| 単位 | 再生時の役割 | 主な実装 |
| --- | --- | --- |
| Book | 開始Sectionと各Sectionの遷移先をIDで解決し、作品全体を進める | [Book.gd](../Runtime/Godot/Book/Book.gd) |
| Section | Segmentの順序、進行、頭出し位置を管理する | [Section.gd](../Runtime/Godot/Book/Section.gd) |
| Segment | 複数のBlockを順に再生し、残った時間を次のBlockに渡す | [Segment.gd](../Runtime/Godot/Book/Segment.gd) |
| Block | 背景、各Objの開始時刻、演出時間、UI命令、末尾のWaitをまとめる | [Block.gd](../Runtime/Godot/Block/Block.gd) |
| Obj | 本文、補助テキスト、画像、キャラクター、任意のシーンなどの表示単位 | [BlockEntry.gd](../Runtime/Godot/Block/BlockEntry.gd)、[Runtime/Godot/Obj/NodeObj.gd](../Runtime/Godot/Obj/NodeObj.gd) |

## 編集から再生まで

1. **Editor** — [novelica_block](../addons/novelica_block/) がInspector、Block Timeline、各階層の再生パネルを追加する。シーンツリーの編集、プレビュー、UndoとRedo、保存操作をGodot側で扱う。
2. **読込と保存** — [Runtime/Godot/Text](../Runtime/Godot/Text/) がBookの構造を読み取り、SectionごとのTXTと既定値・詳細JSONを合わせる。UIは `UI.tscn` に保存する。
3. **再生と描画** — Bookから順に子ノードを進める。Blockが背景を切り替え、各Objが文字・画像を表示する。キャラクターはDBから立ち絵や表情を選び、重ねて描画する。
4. **演出と操作** — Fadeで透明度、Slideで位置・拡大率・回転、Quakeで変位を変える。Jitterには乱数を使う。シークバーからSegmentの先頭へ移動するときは、直前までのUI命令も反映する。

## 作品単位で持ち出せるBookを目指す

`Books/` の中の1作品を配布単位とする構想がある。

- **制作時**は複数のBookで素材やキャラクターDBを共有できる。編集用シーンやインポート設定は制作環境で管理する。
- **配布時**は作品の構造、台本、演出、必要なキャラクター定義、共通UIの指定と、参照する画像・フォントなどを1作品分にまとめる。素材IDからBook内の相対パスを解決できるようにし、配布前に参照漏れを検出する。別作品や元のプロジェクトのフォルダ配置に依存しない。
- **再生時**は各Runtimeが素材を自分の方式で読み込み、変換、キャッシュ、解放を行う。Coreには素材IDや寸法を渡す。共通の素材管理方式は要求しない。

共通仕様だけで作ったBookは、対応する形式バージョンの各Runtimeで再生できることを目指す。Godot固有のシーンやシェーダーを使う場合は、共通の代替表現を用意するか、必要な拡張機能をBookに明記する。代替のない必須機能に未対応なら再生前にその箇所を知らせる。

### 現状と検証方法

現在の保存形式は編集用。台本やDBの `res://`、JSONに記録したGDScriptのパス、`UI.tscn`、Godot側の既定フォントなどがあるため、`Books/SuKawaii/` のコピーだけでは完結しない。配布用の書き出しは未実装。

最初の検証では「ハロースウ」を1作品分だけ書き出し、元の素材やプロジェクトを参照できない環境で開く。通常再生と全Segmentの頭出しで、Blockの順序と尺、話者、本文、背景、表情、UI状態を制作時の同じ版と比較する。Jitterの乱数値や描画ピクセルの完全一致は求めない。

## 今後の計画

将来はシナリオ解析、進行、イベント、演出計算、状態管理を共通のCoreに分け、C++化する計画がある。各プラットフォームのAdapterが素材管理、描画、入力、音声を担当する。Godotに加え、UnityやWebAssemblyでの利用を目指す。

音声については、再生の指示やタイミングをCoreで扱い、音源の読込や実際の再生を各プラットフォームが受け持つ構想がある。専用のBGM・効果音制御、選択肢や条件に応じた汎用の分岐機能は今後の課題である。

[プロジェクト構成](ProjectLayout.md) · [UIとSeek](UI.md) · [TXTの仕様](BookTextSync.md)
