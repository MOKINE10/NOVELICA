# Bookで作品を作る

Bookは一作品をまとめる単位です。一つのGodotプロジェクトに複数のBookを置き、背景やキャラクター素材を共有できます。

```text
Book
├── Section「朝の教室」       台本ファイルは 朝の教室.txt
│   ├── Segment1             シークで戻れる会話の先頭
│   │   ├── Block1           背景を表示する
│   │   └── Block2           キャラクターが登場し、挨拶する
│   └── Segment2
│       └── Block1           次の会話を始める
├── Section「放課後」
└── UI                       シークバーやボタン
```

上の図は、構造を示すために短くした例です。実際の章は、[Segment 100〜200個ほど](Section.md#章を構成する)で構成してください。

## 最初の場面を作る

1. [Templates/Book.tscn](../Templates/Book.tscn) を開き、たとえば `Books/Classroom.tscn` として別名保存します。設定や台本は `Assets/Books/Classroom/` に保存されます。
2. BookのInspectorから **Add Section** を押し、Section名を「朝の教室」にします。**First Section** にそのSectionを指定します。
3. 追加したSectionを展開し、最初から用意されている `Segment1 → Block1` を選びます。
4. Blockで **Main Text → + Add Object** を使い、**Text** に本文、**Speaker** に話者名を入れます。**Playback → Wait** を2秒にして、末尾に読む時間を取ります。
5. **Save Path** を確認して **Save TXT** で保存します。Bookを選び、下部の **Book Playback → Play Book** で最初から確認します。

## 台本から会話を足す

保存先の `朝の教室.txt` の末尾に次の例を追記します。話者のないBlockは地の文になります。

```text
[Segment]
[Block]
[シキネ]
ねえ、何を書いてるの？
[Wait]2.0

[Block]
[スウ]
……ひみつ。
[Wait]1.5
```

**Reload TXT** で読み戻し、新しいSegmentを選んで再生します。省略したIDやウィンドウ指定は次の **Save TXT** で補われます。新しいBlockに背景や立ち絵を出す場合は、そのBlockにも設定します。前の配置を使いたい場合はInspectorの [Objects Only](Block.md#複製範囲) が便利です。

## 決まった形の場面を使い回す

章の見出しやアイキャッチのように、絵や声だけを変えて何度も使う場面は、Bookの下の `Functional` に[Functional Segment](Interaction.md#functional-segment)として一つ作り、必要な所から呼び出します。シークバーの区切りには数えません。

## 作品を管理する

| 変えたいもの | 設定 | 何に使うか |
| --- | --- | --- |
| 作品の表示名 | BookのTitle | 作品タイトル |
| 保存フォルダ名 | Rename Book… | Script Rootの下に置くフォルダ |
| 章の名前 | Sectionのノード名 | SectionごとのTXTファイル名 |
| 章の中の見出し | Segmentの[Chapter](UI.md#シークバーのプレビュー) | シークバーとブックマークの一覧に出る |
| 背景の合わせ方 | [Bg Fit](Block.md#bg) | 画面と比率の違う背景を、切るか、全体を収めるか、引き伸ばすか |
| 画面に対する表示 | [Screen Fit](Game.md#画面の大きさに合わせる) | ゲーム全体を、どの大きさや縦横比の画面でどう見せるか |
| 読む順番 | First SectionとNext Section | Section間の経路 |

TXTは作品の一部です。詳細設定、UI、画像やフォントも復元に必要です。別の作業環境で編集するときは[保存一式](BookTextSync.md#保存一式)と参照素材を揃えてください。

[再生と編集](BookPlayback.md) · [Section](Section.md) · [Segment](Segment.md) · [Block](Block.md)
