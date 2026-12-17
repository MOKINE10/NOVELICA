# 再生範囲とSectionの経路

演出の確認にはBlock、会話のテンポの確認にはSegment、章の流れにはSection、作品全体の確認にはBookを選びます。

| 選択するノード | 下部パネルの操作 | 再生する範囲 |
| --- | --- | --- |
| Book | Book Playback → Play Book | First Sectionから経路の終端まで |
| [Section](Section.md) | Section Playback → Play Section | その章の先頭から最後のSegmentまで |
| [Segment](Segment.md) | Segment Playback → Play Segment | その会話の先頭から最後のBlockまで |
| [Block](Block.md) | Block Timeline → Play | 選択した演出だけ |

再生範囲を切り替えると、上位の再生は停止します。**Stop** はその時点の画面を残し、**Reset** は配置のプレビューに戻します。未保存の変更があるときは **Save and Play** で保存してから再生します。Book内ではどの範囲を選んでも[保存対象](BookTextSync.md#再生前の保存)はBook全体です。

## 経路をつなぐ

[プリン争奪戦](../Examples/BookDemo.tscn)（Codex作）を開くと、シーンツリーではLastPuddingが先頭にあります。F6で再生するとBellから始まります。経路は次の設定で決まります。

| 設定場所 | プロパティ | 遷移先 |
| --- | --- | --- |
| Book | First Section | [Bell](../Books/BookDemo/Bell.txt) |
| Bell | Next Section | [Sprint](../Books/BookDemo/Sprint.txt) |
| Sprint | Next Section | [LastPudding](../Books/BookDemo/LastPudding.txt) |
| LastPudding | Next Section | `[End]` |

SectionはIDで参照します。名前やツリー順を変えても経路は維持されます。参照先を削除した場合は、次の再生前に選び直してください。循環経路も指定できますが、時間が進まない循環はエラーで停止します。

BookのInspectorではSectionを追加、複製、移動、削除できます。複製すると配下のSegmentとBlockにも新しいIDが付きます。**Auto Advance** をオフにするとSection完了時の表示を保ち、**Next Trigger** または `next_section()` で進みます。

## 実行画面で確認する

F5は[ハロースウ](../Books/SuKawaii.tscn)、F6は開いているシーンを実行します。[シークバー](UI.md)では現在のSection内のSegmentに移動できます。最後のSectionが終わると最終画面が残ります。
