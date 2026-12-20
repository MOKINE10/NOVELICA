# Segmentの音声操作

音声はSegmentに置きます。台詞にもBlockにも直接紐づかないので、画面が次の台詞に切り替わっても声を続けたり、次の人の声を先に入れたりできます。Inspectorの1項目は、選んだトラックに対する1回の操作です。

## 最初の音を鳴らす

1. シーンツリーでSegmentを選び、Inspectorの **+ Add Audio Control → SE Play** を選びます。
2. **Choose Audio…** から `Resources/Assets/Audio/Chime.wav` を選びます。長さは1秒です。
3. **Sync Block Head** をオンにし、**Block** で鳴らす位置を選びます。最後まで鳴らしてから次のBlockに進む場合は **Wait for Completion** もオンにします。
4. **Segment Playback → Play Segment** で確認します。未保存のときは **Save and Play** で保存できます。

同じフォルダに0.25秒の `Tap.wav` もあります。どちらも確認用に合成した音で、NOVELICAの[MIT License](../LICENSE)で利用できます。素材は `res://Resources/` 以下のWAV、Ogg Vorbis、MP3を指定できます。ファイルの移動や改名後は選び直してください。

## トラックとチャンネル

| トラック | 用途 | 引き継ぎ |
| --- | --- | --- |
| BGM | 楽曲 | 1トラック。次のSegmentやSectionでも継続 |
| Ambient | 雨音や教室のざわめき | BGMと独立した1トラック。次のSegmentやSectionでも継続 |
| Voice | 台詞、笑い声、息遣い | 複数のChannelを使え、Segment末尾で停止 |
| SE | 効果音 | 複数のChannelを使え、Segment末尾で停止 |

**Channel** は0から始まる整数です。必要な番号を直接入力でき、間の番号を用意する必要はありません。Voice 0とSE 0は別々に鳴ります。同じ種類、同じ番号でPlayを重ねると、先に鳴っていた音を止めて新しい音を先頭から再生します。

掛け合いであれば、1人目を **Voice Play / Channel 0** でBlock 1に同期し、2人目を **Voice Play / Channel 1** でBlock 2に同期します。2人目の **Start Offset** を `-0.2` にすると、台詞が切り替わる0.2秒前に声が入ります。1人目の声はBlock 2にまたがっても鳴り続けます。

## 操作とフェード

4種類のトラックにそれぞれ **Play**、**Stop**、**Volume** があります。**Fade Duration** は秒数です。0なら即時、正の値なら音量を線形に変えます。

| 操作 | 動作 |
| --- | --- |
| Play | 音源を開始。フェードを付けた場合は無音から指定のVolumeまで上げる |
| Stop | 現在の音量から無音にして再生を止める |
| Volume | 再生位置を保って指定の音量へ変更。0%でも再生を続ける |

- **Volume** は100%で原音の音量です。VoiceとSEのPlayには **Pitch**（1が等速）と **Pan**（左端が−1、中央が0、右端が1）があります。
- BGMとAmbientは **Loop** が標準でオンです。同じファイルが同じトラックで再生中なら、Playを繰り返しても先頭に戻らず、音量やフェードもそのままです。音量を変えるときはVolumeを使います。
- 別の曲をPlayすると、その時点で前の曲を止めます。クロスフェードはありません。たとえば1.0秒で **BGM Stop** を開始して0.5秒かけて消し、1.5秒で次の **BGM Play** を開始して0.3秒かけて出します。
- 停止中のトラックへのStopとVolumeは無効です。フェード中に新しいVolumeやStopを入れると、その時点の音量から新しい指示に切り替わります。

## Group終了時のフェードアウト

シーンツリーでGroupを選び、Inspectorの **Audio on Exit** を開きます。**BGM Fade Out** と **Ambient Fade Out** はそれぞれ初期値2秒、0秒で即停止です。10秒を超える場合は数値を入力します。

Route末尾のOn Endが完了してGroupを抜けるとき、最後の画面を保ち、再生中のBGMとAmbientを現在の音量から同時に下げます。Groupに入る前から続いていた音も対象です。両方が停止したら次のSegmentまたはSectionへ進みます。BGMが2秒、Ambientが0.5秒なら待つのは計2秒です。すでに無音なら待ちません。途中で音源が終わる場合や、先に指定したStopが早く終わる場合はその時点で停止します。VoiceとSEは従来どおりSegment末尾で止まります。

- Group外を指定した **Set Next Segment** もフェード完了後に移動します。プレイヤーのシークとStopは即時です。
- 複数のGroupを同時に抜ける場合は最も内側の設定を使います。合流後のBGMは必要に応じて改めてPlayを指定します。
- Groupの終了処理はSectionまたはBook再生で確認できます。フェード中の表示は **Group Audio Fade Out** です。BlockのWaitやSegmentの音声タイムラインには加算しません。

## 時刻と待ち時間

**Start Offset** は0.1秒刻みです。通常はSegment先頭からの秒数です。**Sync Block Head** をオンにすると対象Blockの先頭を基準にし、負の値も使えます。Segment先頭より前になる場合は0秒から鳴ります。Blockを並べ替えたり、前の演出を伸ばしたりすると、自動で時刻が変わります。同時刻の操作はInspectorの上から順に適用します。矢印で順番を変え、×で削除できます。

**Wait for Completion** は同期先のBlockがあるときに選べます。標準はオフです。

| 操作 | オンのときに待つもの |
| --- | --- |
| Voice Play、SE Play | 音源の長さをPitchで割った再生時間 |
| BGM Play、Ambient Play、全トラックのStopとVolume | Fade Duration |

映像と音声のうち、最後の完了予定時刻までBlockを保ちます。複数の待機は並行し、最後に作者が入力したBlockの **Wait** を加えます。Wait欄の数値は書き換えません。たとえば映像が0.8秒、0.2秒後から1秒のSE、手動Waitが0.3秒なら、チェックを入れた場合のBlockの長さは1.5秒です。

待機は設定から決めた予定尺です。後で別の操作を重ねて音を途中で止めたり、同じBGMの再生指示が無視されたりしても、予約した時間は残ります。後続Blockから負のOffsetで音を重ねてもBlockの開始時刻が循環しないための規則です。

**Segment Playback** の時間軸では、音声待ちで延びた部分が青、手動Waitがオレンジです。停止中に各操作の左端のマーカーを左右にドラッグすると、同期先を保ってStart Offsetを変更できます。**End** がSegmentの終端です。VoiceとSEはここで止まり、切れる音には **Cut** が付きます。終端より後の操作は実行しません。必要に応じて待機を設定してください。

## 再生と頭出し

- Bookでは実際に通ったSectionの状態を次に引き継ぎます。Section内では各Segmentの先頭で鳴っているBGMとAmbientのファイル、曲中位置、ループ、音量、進行中のフェードを計算して記録します。操作がないSegmentでも継続します。
- シークでは移動前の音を止め、移動先の先頭状態を復元してから、そのSegmentの0秒の指示を適用します。飛ばした場面のVoiceやSEは鳴らしません。
- Segment単体のプレビューでも、同じSectionの先行Segmentを計算します。別のSectionからの流入は、BookでそのSectionに入ったときの記録があれば使います。Section単体のPlayは無音から始まります。Block単体のPlayは画面演出のみです。
- 再生範囲を最後まで進めるかStopすると、その範囲で使った音を止めます。

## 編集と保存

**Duplicate All** とSegmentの **Copy／Paste** は音声操作を含み、同期先を複製先のBlockに付け直します。**Objects Only** は音声操作を含みません。同期先を削除した場合は、**Missing Block** の操作で別のBlockを選ぶか、同期を外すか、操作自体を削除してください。音源未指定や同期先不明の状態ではBookのTXT同期と再生を開始できません。

操作はシーンと[Book.json](BookTextSync.md#保存一式)に保存します。台本TXTの記法は変わりません。各Segmentの先頭状態と待機による延長は再計算するため、保存先に重複して持ちません。
