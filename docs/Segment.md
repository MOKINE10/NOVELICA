# Segmentで会話を区切る

Segmentは[シークバー](UI.md)から頭出しできる単位です。会話なら2〜4ターン、5〜10秒ほどを目安に、聞き直したい場面の先頭で区切ります。長さやBlock数に制限はありません。一つの章は[100〜200個ほど](Section.md#章を構成する)のSegmentで構成します。

## 自動進行

Blockはツリーの上から順に再生します。背景・オブジェクト・UIのうち最後の演出と、指定した[音声の完了待ち](Audio.md#時刻と待ち時間)が終わり、[Wait](Block.md#wait)が過ぎると次のBlockに進みます。所要時間が0秒のBlockはすぐに通過します。最後のBlockが終わると、その表示を保ちます。

頭出しで見せたい人物や台詞は先頭のBlockに置きます。前の場面から人物が退場する演出は、直前のSegmentの末尾に置くと、会話の先頭から再生しても自然に始まります。

[BookDemo](../Examples/BookDemo.tscn) を開き、シーンツリーで `Bell → Segment1` を選んで **Segment Playback → Play Segment** を押すと、冒頭の2つのBlockを続けて確認できます。

## クリックで読み進める

Segmentの **Advance Mode** を **Click** にすると、Segmentの最後で止まり、読む人のクリックを待って次のSegmentに進みます。初期値の **Auto** は、待たずに次へ進みます。

読む人の操作の単位はSegmentです。Segmentの中では、Blockがいくつあっても時間で進み、途中では止まりません。**クリックごとに見せる文は、文ごとにSegmentを分けてください**。

- 途中でクリックすると、Segmentの最後まで一度に進みます。文は全文が出て、演出は終わりの状態になります。もう一度クリックすると次のSegmentに進みます。
- 文が出そろい、演出も終わっていれば、1回のクリックで次に進みます。声やSEの終わりは待ちません。
- 左クリック、タップ、Enter、Space、マウスホイールの下回し（トラックパッドは2本指）で進めます。ボタンやスライダーを押したときと、一時停止中は進みません。
- Enter、Space、ホイールの押し込みは、押している間、クリックを繰り返します。0.25秒たつと始まり、その後は0.1秒ごとです。ホイールを回し続けたときも、0.1秒に1回より速くは進みません。スクロールできる一覧やスライダーの上では、ホイールで物語は進みません。
- 連打している間と、押しっぱなしで繰り返している間は、最後のBlockの文字送りを待たずに全文を一度に出します。クリック1回でSegmentが1つ進みます。連打とみなすのは、0.3秒より短い間隔で3回目からです。操作を0.3秒止めるか、キーを離すと、次の本文から文字送りに戻ります。
- 同じ操作は、Blockの **Wait For Click**、Functionの **Wait Click**、[動画のスキップ](Block.md#動画を飛ばす)にも効きます。時間で進む場面では何も起きません。
- 最後へ進んでも、話している途中の声は続きます。次のSegmentに進むと止まります。飛び越えた声とSEは鳴りません。BGMは続きます。
- 動画のあるBlockは、手前の文を読むためのクリックでは飛び越えません。動画の頭で止まり、その先は動画の[Skip](Block.md#動画を飛ばす)に従います。
- 最後のBlockの文字は、読む人が選んだ[文字速度](Settings.md)で出ます。途中のBlockの文字は、時間軸を保つために作者の文字速度で出ます。
- 最後のBlockの **Wait** は使いません。途中のBlockのWaitは、文を読む時間になります。
- 最後のBlockに本文があると、[再生速度](BookPlayback.md#再生速度と一時停止)はそのBlockには効きません。
- 本文のないSegmentも、Clickなら最後で待ちます。背景の切り替えなど、待たずに進めたいものはAutoにするか、次の文と同じSegmentの前のBlockに置きます。
- シークバーの移動先と、ブックマークから再開する位置は、Autoと同じくSegmentの先頭です。

前のSegmentの台詞を残して書き足すには、Main Textの[Append](Block.md#文字送りと追記)を使います。待っている印の▼と文字速度のスライダーは[UIの部品](UI.md#再生の操作部品)にあります。

エディタでは **Segment Playback** の **Click** で進めます。時間軸は、文字速度の初期値で読んだ場合の目安です。

## インタラクション

**+ Add Function** で、最初のBlockの前（On Start）と最後のBlockの後（On End）に入力待ち、タイマー、条件式、ゲームへの通知、変数設定、次のSegmentの指定を追加できます。[設定と分岐の例](Interaction.md)を参照してください。Duplicate AllとCopy／PasteはFunctionも複製します。

## 音声

Inspectorの **+ Add Audio Control** からBGM、Ambient、Voice、SEを操作できます。[音声の設定](Audio.md)はSegment単位です。**Segment Playback** の時間軸で各操作の開始位置を変更できます。

## 複製と編集

- **Add Group** は選択中のSegmentの直後に[分岐](Interaction.md)を追加します。同じSectionまたはRouteに入り、RouteAとRouteBにはそれぞれ空の `Segment1 → Block1` が作られます。Segment単体のシーンでは無効です。
- **Add New Segment** は直後に同じ構成のSegmentを追加します。標準の **Objects Only** は配置を残し、演出を初期化します。右のメニューから **Duplicate All** を選ぶと演出も複製します。[複製範囲](Block.md#複製範囲)はBlockと共通です。
- **Copy／Paste** は確認後に全Blockの内容を置き換えます。貼り付け先のSegment IDと位置は維持し、BlockのIDは先頭から再利用して不足分を発行します。
- **Delete** は確認後に配下のBlockごと削除します。空から作る場合は[SectionのAdd Segment](Section.md#sectionからの編集操作)を使います。

各操作はUndo／Redoに対応します。Block名はツリー順に `Block1`、`Block2` と振り直します。複製したものには新しいIDが付きます。再生前に、空のオブジェクト、各Block内の名前やLayerの重複を確認してください。
