# 再生範囲とSectionの経路

演出の確認にはBlock、会話のテンポの確認にはSegment、章の流れにはSection、作品全体の確認にはBookを選びます。

| 選択するノード | 下部パネルの操作 | 再生する範囲 |
| --- | --- | --- |
| Book | Book Playback → Play Book | First Sectionから経路の終端まで |
| [Section](Section.md) | Section Playback → Play Section | その章の先頭から最後のSegmentまで |
| [Segment](Segment.md) | Segment Playback → Play Segment | その会話の先頭から最後のBlockまで |
| [Block](Block.md) | Block Timeline → Play | 選択した演出だけ |

再生範囲を切り替えると、上位の再生は停止します。**Stop** はその時点の画面を残し、**Reset** は配置のプレビューに戻します。保存していない変更も[そのまま再生します](BookTextSync.md#再生と保存)。

## 経路をつなぐ

[プリン争奪戦](../Examples/BookDemo.tscn)（Codex作）を開くと、シーンツリーではLastPuddingが先頭にあります。F6で再生するとBellから始まります。経路は次の設定で決まります。

| 設定場所 | プロパティ | 遷移先 |
| --- | --- | --- |
| Book | First Section | [Bell](../Assets/Books/BookDemo/Bell.txt) |
| Bell | Next Section | [Sprint](../Assets/Books/BookDemo/Sprint.txt) |
| Sprint | Next Section | [LastPudding](../Assets/Books/BookDemo/LastPudding.txt) |
| LastPudding | Next Section | `[End]` |

SectionはIDで参照します。名前やツリー順を変えても経路は維持されます。参照先を削除した場合は、次の再生前に選び直してください。循環経路も指定できますが、時間が進まない循環はエラーで停止します。

BookのInspectorではSectionを追加、複製、移動、削除できます。複製すると配下のSegmentとBlockにも新しいIDが付きます。Sectionが終わると、自動で次のSectionに進みます。クリックを待たせたい場面は[Segmentごとに指定](Segment.md#クリックで読み進める)します。

## 再生速度と一時停止

[PlaybackDemo](../Examples/PlaybackDemo.tscn)（Claude Code作、声の代わりに自作の合成音を使用）で試せます。操作に使う部品は[UI](UI.md#再生の操作部品)を参照してください。

再生速度は7段階です。全Bookに共通の[読者の設定](Settings.md)で、作品には保存しません。

| `speed_level` | −3 | −2 | −1 | 0 | 1 | 2 | 3 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 名前 | 鬼おそ | おそい | おそめ | ふつう | はやめ | はやい | 鬼はや |
| 所要時間 | 1.5倍 | 1.25倍 | 1.125倍 | 1倍 | 0.875倍 | 0.75倍 | 0.5倍 |

- 変更は次のBlockの先頭から反映します。
- 声、本文、背景、絵の演出、UI Controls、Waitがまとめて伸び縮みします。声の高さは変わりません。
- 声の用意が間に合わないときは、[できるまで進行を待ちます](Audio.md#再生速度との関係)。
- BGM、Ambient、SEの音そのものは等速です。鳴り始める時刻と音量のフェードは速度に合わせます。
- [クリックで読み進める](Segment.md#クリックで読み進める)Segmentで、最後に待つ本文のBlockは等速です。文字の速さは[文字速度](Settings.md)で変えます。
- 動画のあるBlockは、声も含めて全体を等速で再生します。
- Wait Timer、入力の制限時間、Group終了時のフェードアウトは等速です。General内のアニメーションも、それぞれの速さで動きます。

一時停止すると、進行、声、効果音、動画、General内のアニメーションが止まり、入力も受け付けません。BGMとAmbientは流れ続けます。止めたい場合は `book.music_paused = true` を指定すると、停止中だけBGMとAmbientも止まります。再開すると続きから進みます。前後のSegmentへの移動、やり直し、シークバーの操作では、移動先から再生を再開します。

| 操作 | API |
| --- | --- |
| 速度 | `NovelicaSettings.shared().speed_level`、`speed_changed(level)` |
| 一時停止 | `book.pause()`、`book.resume()`、`book.paused`、`paused_changed(value)` |
| 移動 | `book.previous_segment()`、`book.restart_segment()`、`book.next_segment()` |
| 移動できるか | `book.can_move(-1)`、`book.can_move(0)`、`book.can_move(1)` |

移動できるのは現在のSectionの中で、通る経路が決まっている範囲だけです。エディタの[Controller](Interaction.md#controller)ではSectionやSegmentの単独再生でも一時停止・再開、前後移動、やり直し、シークができます。再生速度の変更はBook再生専用です。

## 実行画面で確認する

F5は[最初の画面](Game.md#最初に開くゲーム)、F6は開いているシーンを実行します。[シークバー](UI.md)では現在のSection内のSegmentに移動できます。ドラッグ中は[行き先の画像と章名](UI.md#シークバーのプレビュー)が出ます。最後のSectionが終わると最終画面が残ります。
