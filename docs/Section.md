# Sectionで会話を並べる

Sectionは一つの章に相当し、台本のファイルを分ける単位です。Sectionの名前は自由に付けられます。**Title** と **Memo** は再生順やファイル名に影響しません。

[BookDemo](../Examples/BookDemo.tscn) を開き、シーンツリーで `Bell → Segment1 → Block1` を選ぶと、その場で内容を編集できます。章全体を確認するときは `Bell` を選び、**Section Playback → Play Section** を押します。

## 章の区切り方

一つのSectionに入れるSegmentは、**100〜200個ほど**を目安にします。シークバーは一つのSectionの全体を表すので、章の長さがそのまま使いやすさに出ます。

- **多すぎるとき**　一つ分の幅が狭くなり、狙った場面に止めにくくなります。
- **少なすぎるとき**　つまみが大きく飛び、動かせる範囲もその章の中だけになります。シークバーはSectionをまたいで移動できないので、短い章に細かく分けると、自由に見返せないまま場面が途切れ、視聴体験が悪くなることがあります。

話の区切りが目安より短いときは、Sectionを分けずに、Segmentの[Chapter](UI.md#シークバーのプレビュー)で章の名前だけを付けられます。目安なので、数による制限や警告はありません。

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

各Segmentをツリー順に再生し、同じ背景ならそのまま次へ進みます。クリックを待たせたい場面は[Segmentごとに指定](Segment.md#クリックで読み進める)します。

[Book](BookPlayback.md)から再生すると、Sectionの完了後は **Next Section** に従います。章内でどこから再開できるようにするかは[Segment](Segment.md)で決めます。
