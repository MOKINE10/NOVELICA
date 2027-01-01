# モバイルで試す

Godot 4.6.1と同じ版のExport Templatesを用意し、Project → Exportを開きます。起動シーンはNovelicaProjectです。タイトルの「話を選ぶ」から「スウかわいい」を開けます。横画面を想定しています。

## Android

1. Editor SettingsのExport → AndroidでJava SDK、Android SDK、デバッグ用キーストアの設定を確認します。
2. Androidプリセットを選び、会社や作品に合わせてPackageのUnique Nameを設定します。初期値は com.example.novelica です。
3. Export ProjectでDebugをオンにし、build/NOVELICA.apkに書き出します。arm64-v8a向けです。USBデバッグを許可した検証端末には `adb install -r build/NOVELICA.apk` でインストールできます。署名が異なる既存アプリは更新できません。保存データを残すには別の識別子で試してください。

AndroidのみCompatibility描画を使います。通常のプレイヤーでは通信権限を追加していません。BackendDemoを別途起動して通信する場合はPermissions → Internetが必要です。

## iOS

標準の **Audio → General → iOS → Session Category** は **Playback** です。iPhoneの消音モード中もメディア音量に従って再生します。消音モードを優先する作品はAmbientを選びます。変更後はGodotで再書き出しし、Xcodeで再ビルドしてください。

1. iOSプリセットでApp Store Team IDと自分のBundle Identifierを設定します。最低OSは15.0です。Export Project Onlyをオンのまま使います。
2. build/iosを作り、Export Projectでその中へ書き出します。出力先に .ipa を指定しても、この設定ではXcodeプロジェクトまでを生成します。
3. NOVELICA.xcodeprojを開き、Signing & CapabilitiesでTeamを選択し、接続したiPhoneまたはiPadを選んでRunします。再書き出しでXcode側だけの変更が失われるため注意してください。

## 作品を移す前に

- モバイルではデスクトップ用native_videoとMP4、MP4を参照するInteractionDemoを除外します。動画はOGVまたは[WebM（VP9）](Block.md#video)を使用できます。両OSともWebMは実機での負荷、音声と同期を確認してから採用してください。
- [共通の書き出し処理](Game.md#書き出す)で画面・翻訳とBook別のStyle.jsonを収録します。台本はBookシーンのものを使います。独自の素材を除外対象に置いている作品はフィルタを見直してください。
- 配布時は正式署名、識別子、バージョンとビルド番号、各ストアの要件を別途確認します。実機ではタッチ、画面端、音声、動画、保存・再開、バックグラウンド復帰を確認してください。
