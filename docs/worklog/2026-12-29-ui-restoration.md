# UIの復元、音声の同期、台詞の確定と保存の確認

レビューで確認した5項目を修正。作者向けに[UIの状態の決め方](../UI.md#uiの状態をどう決めるか)を追加した。移植とデータへの影響は[互換性の記録](../CorePortingLog.md#uiの復元)を参照。

1. シーク・ロード時の表示再設定や、その後に発生する部品の通知からBookの変数を再更新しない。通常の入力は引き続き反映する。
2. TXTとシーンツリーでSegmentを複製するとき、同じSegment内でBlock IDと音声の同期先を対応付ける。Block単独の複製では先のBlockに同期する。
3. StoryPanel、ゲームの画面、ダイアログ、手動停止、画面非表示が重なっても、それぞれの停止理由が解消されるまで待つ。フレームをまたぐEventsの連鎖も32段で打ち切る。
4. 台詞はBlock開始時の変数値を控えて完了時に履歴へ加える。クリックで全文を出しただけの段階や、Offset・Wait中の中断は未完了として扱う。
5. エディタで破棄済みの部品への遅延呼び出しと、非アクティブなシーンを保存するときのCanvas参照を修正。Undoの履歴不整合はテストが履歴を直接操作していたため、エディタ経由に変更した。

## 確認

macOS、Godot 4.6.1、プロジェクトの一時コピーで確認した。作品ファイルは変更していない。

- 実行テスト24本が通過。Events、Shown、Log、Audio、Book TXT、Bookmark、Playback Controls、Click Reading、Game、Player、Screens、Screen Elements、Input Kit、Input Panel、Interaction、UI、UI Runtime、UI State Compatibility、Seek Preview、Book Manifest Compatibility、CoreのUI・Audio・Bookmark・Seek Preview。
- GUIで `editor_{events,save,player,stable_save,ui}_review.gd` の5本が通過。BookDemoのプレビューの描画も確認。循環、破損データ、外部変更を与えるテストでは意図した警告や保存拒否を確認。
- 空のGodotプロジェクトでも起動時に `p_name.is_empty()` が出る。一部テスト終了時のObjectDB・リソース残存メッセージも変更前のコピーで再現した。これらは今回の修正対象外。
- A01全編の通しプレイ、ほかのOS、作品独自のスクリプトが起こす副作用は未確認。

## 追記：台詞を残す時点（Claude Code）

上の4は取り消した。完了を待つと、読んでいる途中の台詞がログに出ず、全文が出ていても「>>」で飛ばすと残らないため。利用者の判断で、Segmentに入った時点で全文を残す形にした。経緯は[操作の単位をSegmentにする](2026-12-29-segment-unit.md)にある。

上の1〜3と5は、差分を読み、テストを通して確かめた。不具合は見つからなかった。
