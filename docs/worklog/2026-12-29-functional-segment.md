# Functional SegmentとFade、Save Answer

[承認された設計案](2026-12-29-functional-segment-design.md)の実装。利用者の依頼で、Wait Inputの **Ask Again** を **Save Answer** に改めた。

使い方は[インタラクション](../Interaction.md#functional-segment)、保存の形と移植は[互換性の記録](../CorePortingLog.md#functional-segmentとfade)にある。

## 変えたこと

- Function **Fade** と **Call Segment** を加えた。
- Bookの下に `Functional` を置けるようにした。引数の種類は絵、音、文字、数。
- Segment Playbackに **Preview With** を加えた。
- **Save Answer** はAsk Againと意味が逆で、初期値はオン。動きは変わらない。`ask_again` と書いた作品も読める。見本は新しい書き方に直した。
- 見本 `FunctionalDemo` を加えた。素材は自作。

## A01のコピーで試したこと

A01の本体には触れていない。コピーで、アイキャッチ8か所を1つの `EyeCatch` にまとめ、今の作り方と並べて再生した。全8か所で絵と声が呼び出しごとに替わり、次のSegmentへ進む。

| 項目 | 今の作り方 | 移した後 |
| --- | --- | --- |
| BGMの停止 | Touchが出た時に始まる | 押した0.2秒後に始まる |
| 題の絵と声 | 押した約1秒後 | 押した0.2秒後 |
| 会話の窓とシークバー | 押した瞬間に消える | 窓は0.2秒で薄れ、シークバーとボタンは0.2秒後に消える |
| 次へ押せる時 | 絵ごとに決めた時間の後（声の終わりとほぼ同じ） | 声が終わってから |

今の作り方でBGMの停止と効果音がTouchを押す前に始まるのは不具合。長さ0秒で `Wait For Click` のBlockは、次のBlockの始まりと同じ時刻で待つので、次のBlockの音も鳴り始める。A01が使っている版（`69538c1`）でも起きる。`Wait For Click` は廃止予定なので直していない。移せば起きない。

移すための変換は確認用の使い捨てで、A01の `tools/a01/convert.py` には入れていない。効果音はWait Inputのボタンの音を使った。

## 残っているもの

- A01本体への適用と、`Wait For Click` の廃止。[次の作業](2026-12-29-remove-wait-for-click.md)で行った。
- A01のエンジンを入れ替えるときは、[例題とエンディングの分割](2026-12-29-segment-unit.md#残っているもの)も同時に行う。

## 確認

macOS、Godot 4.6.1、プロジェクトの一時コピーで確認した。

- 全テスト131本のうち130本が通過。`editor_player_review` は、ほかの確認と重なって60秒の制限にかかり、単独でやり直して通った。
- `FunctionalDemo` を実画面で再生し、会話、Fadeの途中、見出し、ホワイトアウト、明けた後の画面を見た。
- エディタの操作は `editor_functional_review` を画面ありでも通した。その後に直した3点（文字の引数の初期値を2D画面に出す、ファイルのない音をTimelineの自分の行に出す、FunctionalでAdd Groupを選べなくする）は、画面では見直していない。
- 未確認：スピーカーでの聴感、実際のマウスとトラックパッドでの手触り、縦横比の違う背景へのFade、書き出したアプリ、A01全編の通し。

## 後から直したこと

`FunctionalDemo` を開くと「An incoming node's name clashes with UI/Root」と出た。見本を作った使い捨てのプログラムが、UIを参照と中身の両方で保存し、`Root` が2つになっていた。参照と、再生中だけに付く見た目のデータを外した。画面は変わらない。ほかの見本とA01にはない。[test_project_layout](../../tests/test_project_layout.gd)で、UIが1つだけかを確かめるようにした。

`FunctionalDemo` のBookで **Autoplay** がオフのままで、F6を押しても最初の画面で止まっていた。オンにした。確認では命令で再生を始めていたため、気づかなかった。F6と同じ起動で、マウスのクリックだけで最後まで進むことを確かめ、テストでもAutoplayを見るようにした。
