# NOVELICA Section再生（初期実装）

更新日: 2026-12-11

Sectionは直接の子にSegmentを並べ、Sceneツリーの順番で再生する。Segment内ではこれまでどおりBlockが自動進行する。

## 試し方

`Examples/SectionDemo.tscn`を開き、ルートのSectionDemoを選んで下部の`Section Playback` → `Play Section`を押す。F6でもAutoplayで再生する。

Segmentは2〜4ターンの会話、5〜10秒程度を目安とする短い区切り。物語は多数のSegmentをつなげて作る。Blockはその中の演出単位であり、1秒以下になる場合もある。会話ターンとBlockは必ずしも1対1ではない。秒数・ターン数は目安であり制限ではない。

SectionDemoは5つのSegment・合計10Blockに分け、各Segmentを2ターン・約6〜6.5秒にした。エーコとスウがノートを取りに戻り、その後、お礼のプリンの話をする。10個のBlockの内部ID・設定は維持している。従来のSegmentDemo／SegmentEpilogueは単独再生用サンプルとして残すが、SectionDemoからは参照しない。

## 構成

```text
Section（Runtime/Godot/Book/Section.gd）
├─ Segment
│  ├─ Block1
│  └─ Block2 …
└─ Segment
   ├─ Block1
   └─ Block2 …
```

Sectionを開いたまま、Sceneツリーの`Segment1`→`Block1`を展開・選択して、既存Inspector／Timelineで直接編集する。SectionDemoのSegment・Blockは全てSectionが所有するローカルノードであり、外部PackedSceneのインスタンスではない。保存はSectionシーンにまとめて行う。

新しく組み立てる際も、Section以下に`NovelicaSegment`、その下に`NovelicaBlock`をノード追加する構成を基本とする。頻繁にBlockを編集するため、Segmentを別シーンへ分割することを前提にしない。新規SectionはBookのInspectorから追加できる。Section内のSegment順はノードの並び順で決まり、IDや名前でソートしない。Sectionには保存されるランダムIDを持たせる。

- `Play Section`：先頭から再生。再度押すと最初からやり直す。
- `Stop`：現在の表示で停止する。
- `Reset`：最初のSegmentの配置プレビューへ戻る。
- Segment一覧：選択したSegmentをプレビューし、そのInspector／Segment Playbackへ移る。
- `Auto Advance`：標準オン。Segmentが完了したら次へ進む。オフなら完了後の表示を保持して待つ。`Next Trigger`または`next_segment()`で次へ進める。条件式やゲームフラグの評価器はまだ実装しない。

Sectionの共通時計からSegmentを進める。子のAutoplayは抑制し、フレームの余剰時間も次のSegmentへ渡す。空のSegmentは即完了し、無限ループしない。最後は`section_finished(section_id)`を1回通知し、表示を保持する。

BgはSegmentの境界でも引き継ぐ。同じ画像なら再フェードしない。Sectionの再再生では透明から開始する。Segmentを単独で再生する場合も透明から開始する。

一覧・SceneツリーからSegmentやBlockを選んで単独再生すると、Sectionの再生を止めて操作を移す。設定編集・子の追加削除・並べ替えでも進行を停止する。Section内でSegment IDとBlock IDの重複を検証する。

TXT／JSON入出力、条件式評価は今後の開発対象。[Book再生](BookPlayback.md)では開始Sectionと各SectionのNext Sectionで遷移する。現在はGodotシーンから再生する。

## 検証

`tests/test_section.gd`：順次再生、余剰時間、空Segment、Bg継承、停止・再再生、任意の待機、単独再生への操作移行、編集、並べ替え、ID重複。

`tests/editor_section_review.gd`：隔離したEditorPluginから再生パネル、キャラ素材、Stop／Reset、Segment選択、全Segmentの完了を確認する。

## Sectionからの編集操作

SectionのInspector上部でSegmentを選択し、次の操作を行う。

- `Add Segment`：選択中Segmentの直後へ、空のBlock1を持つSegmentを挿入する。未選択なら末尾へ追加する。
- `Duplicate`：選択中Segmentとその全Block設定を直後へ複製する。Segment／Blockには新しいランダムIDを発行する。
- `↑`／`↓`：選択中Segmentを並べ替える。Sceneツリー上のドラッグによる並べ替えも可能。
- `Remove`：確認後にSegmentとそのBlockを削除する。

各編集操作はUndo／Redoに対応する。追加・削除・並べ替え後はSegment1、Segment2…へ振り直す。Section自身は自由な名前を保持し、自動リネームしない。番号とは別に`Title`と複数行の`Memo`を保存できる。これらは再生順や内部IDには影響しない。
