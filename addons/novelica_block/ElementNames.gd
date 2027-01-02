@tool
extends RefCounted
# What the elements are called, and what they are for, in the language of the editor.
const Elements = preload("res://Runtime/Godot/UI/UiElements.gd")
# Types which have another name for the author.
const NAMES := {"Press": "PressButton"}
# {name: [English, Japanese]}
const ABOUT := {
	"UI": ["All elements over the story of this Book.", "このBookの物語に重ねる部品を、まとめて置く所です。"],
	"SeekBar": ["Shows how far the Section has come, and leads to another scene.", "今どこまで進んだかを見せるバーです。つまみを動かすと、その場面へ移ります。"],
	"Text": ["A line of text, also with the value of a variable.", "文字を見せます。{score} のように書くと、変数の値も出せます。"],
	"ValueText": ["Shows a value which an event gives to it, and can answer with it.", "イベントで渡された値を見せて、覚えます。InputPanelの答えにもできます。"],
	"Image": ["A picture.", "画像を見せます。"],
	"Box": ["A plain colored area.", "色の四角です。背景を暗くする幕などに使います。"],
	"Gauge": ["Shows the value of a variable.", "変数の値を、バーや数字で見せます。"],
	"ClickMark": ["Shows that the text waits for a click.", "クリックを待っている間だけ出る印です。"],
	"Toast": ["The place where short messages appear.", "短い知らせが出る場所です。置かなければ右上に出ます。"],
	"Log": ["The texts which have been read. Put it into a StoryPanel.", "読んだ台詞の一覧です。StoryPanelの中に置いて使います。"],
	"Button": ["Tells that it is pressed. What happens then is chosen under its Events.", "押されたことを知らせるボタンです。何が起きるかはEventsで決めます。"],
	"StartButton": ["Begins the first Book.", "先頭のBookを最初から始めます。"],
	"ContinueButton": ["Goes on from the newest bookmark.", "一番新しいブックマークから続けます。データがない間は押せません。"],
	"OpenScreenButton": ["Opens a screen of the NovelicaPlayer.", "NovelicaPlayerの、指定した画面を開きます。"],
	"BackButton": ["Closes this screen.", "今の画面を閉じて、前の画面か物語へ戻ります。"],
	"TitleButton": ["Goes to the title.", "タイトルへ戻ります。"],
	"QuitButton": ["Ends the game. Phones and browsers do not show it.", "ゲームを終えます。スマホとブラウザでは出ません。"],
	"SegmentButton": ["Goes to a Segment.", "指定したSegmentへ移ります。"],
	"LinkButton": ["Opens a page in the browser, after asking.", "確認してから、外部のページを開きます。"],
	"ImageButton": ["Shows a picture large.", "絵を全画面で見せます。もう一度押すと戻ります。"],
	"ResetSettingsButton": ["Puts the settings of the player back.", "音量などの、読者の設定を最初に戻します。"],
	"HideButton": ["Hides the texts and the UI until the next click.", "文字とUIを隠して、絵だけにします。次のクリックで戻ります。"],
	"SkipButton": ["Skips a video while that is possible.", "動画を飛ばします。飛ばせる間だけ出ます。"],
	"Choice": ["Takes one of several answers.", "選択肢から1つを選んでもらいます。"],
	"PressButton": ["Takes a press, a long press or many presses as an answer.", "押す、長押し、連打を、物語への答えとして受け取ります。"],
	"Slider": ["Takes a number.", "つまみを動かして、数で答えてもらいます。"],
	"Toggle": ["Takes on or off, for one or several things.", "オンとオフで答えてもらいます。いくつでも並べられます。"],
	"TextInput": ["Takes a text or a number.", "文字か数を書いてもらいます。"],
	"Dropdown": ["Takes one entry of a long list.", "長い一覧を開いて、1つを選んでもらいます。"],
	"FreeMap": ["Takes a place on a picture.", "絵の上に置いた場所から、1つを選んでもらいます。"],
	"Form": ["Asks several questions on pages.", "複数の質問を、ページに分けて聞きます。"],
	"ScenePicker": ["Takes scenes which have been read. Without Buttons it is only the slider.", "読んだ場面から選んでもらいます。Buttonsを空にすると、スライダーだけになります。"],
	"Panel": ["Holds other elements, which come and go together.", "中の部品をまとめて出し入れする窓です。物語は止まりません。"],
	"StoryPanel": ["A Panel for which the story waits while the player has it open.", "読者が開いている間、物語が止まる窓です。"],
	"InputPanel": ["Takes several inputs together.", "中に置いた入力を、まとめて物語への答えにする窓です。"],
	"List": ["Places what lies in it one after the other, and scrolls.", "中の部品を順に並べ、はみ出せばスクロールします。"],
	"Row": ["Places what lies in it side by side.", "中の部品を横に並べます。"],
	"Column": ["Places what lies in it one below the other.", "中の部品を縦に並べます。"],
	"Grid": ["Places what lies in it in rows and columns.", "中の部品を格子に並べます。"],
	"Group": ["Holds other elements where they are.", "中の部品をまとめます。位置は変えません。"],
	"Effect": ["Lets what lies in it appear softly or pulse.", "中の部品を、ゆっくり出したり明滅させたりします。"],
	"PlaybackButtons": ["Back, again, pause and next.", "前、やり直し、一時停止、次のボタンです。"],
	"SpeedSlider": ["The speed of the playback.", "再生の速さを、読者が選びます。"],
	"TextSpeedSlider": ["The speed of the characters.", "文字の出る速さを、読者が選びます。"],
	"VolumeSlider": ["A volume.", "音量を、読者が選びます。"],
	"UiScaleSlider": ["The size of the texts and buttons in the story.", "物語の文字とボタンの大きさを、読者が選びます。"],
	"SettingToggle": ["The full screen, or an effect on and off.", "全画面や演出のオンとオフを、読者が選びます。"],
	"LanguageButtons": ["The language.", "言語を、読者が選びます。"],
	"BookList": ["The Books to choose from.", "作品の一覧です。押すと始まります。"],
	"BookmarkList": ["The bookmarks, to save or to load.", "セーブとロードの一覧です。"],
	"Gallery": ["Pictures, which can be locked.", "絵の一覧です。条件が揃うまで見せない項目も作れます。"],
	"Encyclopedia": ["An index and what has been chosen in it.", "図鑑です。左の目次から選ぶと、右に内容が出ます。"],
	"PageText": ["A long text with pictures, which scrolls.", "スクロールする長い文章です。間に絵を挟めます。"],
	"Slides": ["Logos and notices one after another.", "ロゴや注意書きを、1枚ずつ順に見せます。"]}

# Empty takes the language of the editor.
static var language := ""

# The name of an element, or empty for a node which is none of NOVELICA.
static func of(node: Node) -> String:
	var type := Elements.type_of(node)
	return NAMES.get(type, type)

static func about(name: String) -> String:
	if not ABOUT.has(name): return ""
	var locale := language if not language.is_empty() else TranslationServer.get_tool_locale()
	return ABOUT[name][1 if locale.begins_with("ja") else 0]
