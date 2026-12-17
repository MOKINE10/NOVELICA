# Segmentで会話を区切る

Segmentは[シークバー](UI.md)から頭出しできる単位です。会話なら2〜4ターン、5〜10秒ほどを目安に、聞き直したい場面の先頭で区切ります。長さやBlock数に制限はありません。

## 自動進行

Blockはツリーの上から順に再生します。背景・オブジェクト・UIのうち最後の演出が終わり、[Wait](Block.md#wait)が過ぎると次のBlockに進みます。所要時間が0秒のBlockはすぐに通過します。最後のBlockが終わると、その表示を保ちます。

頭出しで見せたい人物や台詞は先頭のBlockに置きます。前の場面から人物が退場する演出は、直前のSegmentの末尾に置くと、会話の先頭から再生しても自然に始まります。

[BookDemo](../Examples/BookDemo.tscn) を開き、シーンツリーで `Bell → Segment1` を選んで **Segment Playback → Play Segment** を押すと、冒頭の2つのBlockを続けて確認できます。

## 複製と編集

- **Add New Segment** は直後に同じ構成のSegmentを追加します。標準の **Objects Only** は配置を残し、演出を初期化します。右のメニューから **Duplicate All** を選ぶと演出も複製します。[複製範囲](Block.md#複製範囲)はBlockと共通です。
- **Copy／Paste** は確認後に全Blockの内容を置き換えます。貼り付け先のSegment IDと位置は維持し、BlockのIDは先頭から再利用して不足分を発行します。
- **Delete** は確認後に配下のBlockごと削除します。空から作る場合は[SectionのAdd Segment](Section.md#sectionからの編集操作)を使います。

各操作はUndo／Redoに対応します。Block名はツリー順に `Block1`、`Block2` と振り直します。複製にはInspectorの操作を使うと新しいIDが発行されます。再生前にIDの重複、空のオブジェクト、各Block内の名前やLayerの重複を確認してください。
