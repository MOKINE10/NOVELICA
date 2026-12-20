# Sectionで会話を並べる

Sectionは一つの章に相当し、台本のファイルを分ける単位です。Sectionの名前は自由に付けられます。**Title** と **Memo** は再生順やファイル名に影響しません。

[BookDemo](../Examples/BookDemo.tscn) を開き、シーンツリーで `Bell → Segment1 → Block1` を選ぶと、その場で内容を編集できます。章全体を確認するときは `Bell` を選び、**Section Playback → Play Section** を押します。

## Sectionからの編集操作

| 操作 | 結果 |
| --- | --- |
| Add Segment | 空のBlock1を含むSegmentを選択位置の直後に挿入。未選択時は末尾に追加 |
| Add Group | RouteAとRouteBを含む[分岐](Interaction.md)を挿入。Routeの中でも使用可能 |
| Duplicate | 演出を含めて複製。Segmentと各Blockに新しいIDを発行 |
| ↑／↓ またはツリーのドラッグ | 再生順を変更 |
| Remove | 確認後に配下のBlockごと削除 |

SectionとRouteの直下で、SegmentとGroupを別々に1から数えます。追加・複製・削除・並べ替え・Undo／Redoのたびに番号を振り直します。

GroupのInspectorで **Label** に「帰り道」と入力すると、ツリーには `Group1 帰り道` と表示されます。空欄なら `Group1` です。同じラベルも使えます。次の例ではRouteAの中と外にそれぞれ `Group1` があります。

```text
Section
├─ Segment1
├─ Group1 帰り道
│  ├─ RouteA
│  │  ├─ Segment1
│  │  └─ Group1 寄り道
│  └─ RouteB
├─ Segment2
└─ Group2 駅前
```

## 自動進行

**Auto Advance** は初期設定でオンです。各Segmentをツリー順に再生し、同じ背景ならそのまま次へ進みます。オフの場合は各Segmentの最後の画面で待ちます。**Next Trigger** または `next_segment()` で次へ進めます。

[Book](BookPlayback.md)から再生すると、Sectionの完了後は **Next Section** に従います。章内でどこから再開できるようにするかは[Segment](Segment.md)で決めます。
