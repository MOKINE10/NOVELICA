# Book再生・編集

更新日: 2026-12-11

Book → Section → Segment → Blockの再生階層を実装した。全てBookのSceneツリー内のローカルノードとして展開し、Blockまで直接編集できる。

## 試し方

`Examples/BookDemo.tscn`を開いてF6、またはルートを選択して`Book Playback` → `Play Book`。プリンを目指して走る短い会話を、3Section・6Segment・12Blockで再生する。各Blockは約0.9〜1.3秒、全体は約12秒。会話尺の5〜10秒という目安に対する速度重視の短いサンプルで、時間制限を追加するものではない。

## 経路

- Bookの`First Section`で開始Sectionを選択する。
- Sectionの`Next Section`で完了後の遷移先を選択する。
- `Next Section`の`[End]`でBookを終了する。最終表示を保持する。
- Sectionの名前・Titleをプルダウンに表示し、保存先は変更されないSection IDとする。
- Sectionの並び順は編集用。名前や並び順を変えても経路は変えない。自動リネームは行わない。
- デモのツリー順はLastPudding、Bell、Sprint。実際の経路はBell → Sprint → LastPudding。
- BgはSection間でも引き継ぎ、同じ画像なら再フェードしない。
- Stopで停止、Play Bookで最初から再再生、ResetでFirst Sectionのプレビューに戻る。

Sectionを削除して参照先がなくなった場合や開始Section未指定時は、再生前にエラーとして表示する。無断で他のSectionへつなぎ替えない。循環経路は設定可能だが、時間が進まない循環は停止してエラーを表示し、エディタが固まるのを防ぐ。経路は再生開始時に取得する。

## 編集

空のBookは`Templates/Book.tscn`。Inspector上部のSection一覧からAdd Section、Duplicate、↑／↓、Removeが使える。選択項目の直後へ挿入し、未選択なら末尾へ追加する。削除は確認付きで、Undo／Redoに対応する。複製時はSection・Segment・BlockのIDを新規発行する。

Section名はSceneツリーで自由に変更でき、Title／Memoも保持する。Segment・Blockの番号管理は従来どおり維持する。Book・Section・Segmentの単独再生を切り替えると、上位の再生を止めて対象へ操作を移す。

TXT／JSON入出力・GUIとの双方向編集・通常保存時の同期は実装済み。Book・Section・Segment・BlockのInspector上部のSave TXT／Reload TXT／Open TXT…から操作し、常にBook全体を更新する。エディタ内再生は保存必須で、未保存時はSave and Playモーダルを表示する。[TXT保存・同期](BookTextSync.md)を参照。条件式による分岐は未実装。

UIはBook直下の`UILayer/Root`に配置する。標準のSeek Barで現在のSection内のSegmentへ移動できる。Blockの`UI Controls`から表示・フェードを制御する。詳細は[UI仕様](UI.md)を参照。

## 検証

`tests/test_book.gd`：開始Section、経路、順番に依存しない遷移、改名、欠落参照、停止・再再生、単独再生、0秒循環。
`tests/editor_book_review.gd`：プルダウン、Section複製・Undo、経路保存とエディタ内再生。
