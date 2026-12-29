# Controllerの入力パネルと数値演出

[操作](../Interaction.md#controller)・[互換性](../CorePortingLog.md#controllerの入力パネル)

Section移動で閉じたページがWait Inputで復元されず背景しか見えなかった。再生用パネルを開く際にページを復元する。ControllerにScene Pickerの操作を追加し、再生用GaugeでShuffleとCount Upを動かす。ボタンのTextが空欄なら操作内容にかかわらずButtonを表示する。回答候補も同じ表記にした。操作欄と回答候補の両方でButtonになることをエディタ試験で確認。

Godot 4.6.1の作品コピーで例題からアンケートへ移動し、最初の説明ページの表示を実画面で確認。Shuffleが動き、同意ボタンで進んだ後に81候補から4番を1位に選び、画像と本文を確認した。その後は回答を自動で渡して最後まで再生した。選択時と停止後の保存は基準保存と一致。editor_controller_ui_review、入力パネル、入力部品、シークプレビュー、UI実行の試験も通過。

全設問への手入力、演出音、実際のドラッグ感は未確認。作品固有のラベルやノード名は変更していない。
