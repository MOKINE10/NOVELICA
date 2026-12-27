@tool
extends RefCounted
# The screens with which an author can begin, as they stand in Screens.json.
# Afterwards nothing connects a screen with its template. Plain data only.

const LEAVE_QUESTION := "タイトルに戻りますか？"
const RESET_QUESTION := "すべての設定を初めの状態に戻しますか？"
# What each one is, for the author. The key is also the name it gets.
const KINDS := {
	"Empty": "Only a background. Place any elements on it.",
	"Text": "A title, a long text with pictures, and a button which leads back.",
	"Startup": "Logos and notices one after another. A screen named Startup comes first.",
	"Title": "The name of the work and its buttons. A screen named Title comes after Startup and after the story.",
	"Books": "The Books of the player to choose from.",
	"Load": "The bookmarks, to go on with one or to delete it.",
	"Save": "The bookmarks, to save the current place.",
	"Gallery": "Pictures, which can be locked until a condition is true.",
	"Encyclopedia": "An index and what has been chosen in it.",
	"Config": "The settings of the player.",
	"Menu": "Buttons for the way out of the story. A screen named Menu opens with the cancel key.",
	"Loading": "A screen named Loading is shown while a Book is still being loaded.",
	"StoryButtons": "Lies over the running story, with a menu button.",
}
# {screen: text of the button} in the order of the title and of the menu.
const TITLE_BUTTONS := {"Load": "つづきから", "Gallery": "ギャラリー", "Encyclopedia": "図鑑", "Config": "コンフィグ"}
const MENU_BUTTONS := {"Save": "セーブ", "Load": "ロード", "Encyclopedia": "図鑑", "Config": "コンフィグ"}
const LISTS := {"Books": ["話を選ぶ", "BookList"], "Load": ["ロード", "BookmarkList"], "Save": ["セーブ", "BookmarkList"], "Gallery": ["ギャラリー", "Gallery"], "Encyclopedia": ["図鑑", "Encyclopedia"], "Text": ["", "PageText"]}
# [name, text, type, settings]
const SETTINGS := [["Master", "全体", "VolumeSlider", {}], ["BGM", "BGM", "VolumeSlider", {}], ["Ambient", "環境音", "VolumeSlider", {}], ["Voice", "声", "VolumeSlider", {}], ["SE", "効果音", "VolumeSlider", {}], ["Video", "動画", "VolumeSlider", {}],
	["TextSpeed", "文字の速さ", "TextSpeedSlider", {}], ["Speed", "再生の速さ", "SpeedSlider", {}], ["Language", "言語", "LanguageButtons", {}], ["Quake", "本文の揺れ", "SettingToggle", {"setting": "Override"}], ["Fullscreen", "全画面", "SettingToggle", {}]]
const WHOLE := {"stretch": "both", "margin": [0, 0, 0, 0]}

# The size of the game, and the length which stands for one unit of a game
# whose shorter side has 1080.
var size := [1920.0, 1080.0]
var unit := 1.0
# The file of the letters in Assets, or empty for that of the project.
var font := ""
# The names of the screens to which the buttons can lead.
var screens := []

# kind: one of KINDS. title: the name of the work, or of the page.
func make(kind: String, title := "") -> Dictionary:
	unit = minf(size[0], size[1]) / 1080.0
	match kind:
		"Startup": return {"elements": [{"name": "Slides", "type": "Slides", "place": WHOLE, "settings": {"slides": [{"text": title if not title.is_empty() else "NOVELICA"}]}}]}
		"Title": return {"elements": [_shade("#0d172b")] + _column(title if not title.is_empty() else "題名", _title_buttons())}
		"Menu": return {"elements": [_shade("#0d172bb3")] + _column("", _menu_buttons())}
		"Loading": return {"elements": [_shade("#000000"), _text("Text", "読み込み中", 44, WHOLE)]}
		"Config": return {"elements": [_shade("#0d172bf5"), _title("コンフィグ")] + _settings() + [_below(_button("Reset", "初期設定に戻す", "ResetSettingsButton", {"question": RESET_QUESTION}), -240), _below(_back(), 240)]}
		"StoryButtons": return {"role": "Story", "elements": [
			_put(_button("Menu", "メニュー", "OpenScreenButton", {"screen": "Menu"}), {"from": "top_left", "distance": _of([40, 30]), "size": _of([240, 79])}),
			{"name": "Hide", "type": "HideButton", "place": {"from": "top_left", "distance": _of([296, 30]), "size": _of([160, 79])}, "settings": {"sizing": "Fit Node"}}]}
	if not LISTS.has(kind): return {"elements": [_shade("#0d172b")]}
	var settings := {"sizing": "Design"} if kind in ["Books", "Load", "Save"] else {"text": "ここに文章を書きます。"} if kind == "Text" else {}
	if kind in ["Load", "Save"]: settings.mode = kind
	var result := [_shade("#0d172bf5"), _title(title if not title.is_empty() else LISTS[kind][0]), {"name": "List" if kind != "Text" else "Text", "type": LISTS[kind][1], "place": {"stretch": "both", "margin": _of([60, 137, 60, 144])}, "settings": settings}]
	if kind != "Load": return {"elements": result + [_below(_back(), 0)]}
	# In a row, so that the other one moves to the middle while nothing can be deleted.
	var delete := _button("Delete", "データを削除する", "Button")
	delete.events = {"pressed": [{"target": "List", "do": "ToggleDeleting"}]}
	# The list knows whether there is something to delete.
	result[2].events = {"can_delete_changed": [{"target": "Buttons/Delete", "do": "SetShown", "value": "value"}],
		"deleting_changed": [{"target": "Buttons/Delete", "do": "SetText", "text": "削除をやめる", "when": "value"}, {"target": "Buttons/Delete", "do": "SetText", "text": "データを削除する", "when": "not value"}]}
	var row := [delete, _back()]
	for item in row: item.min_size = _of([440, 84])
	return {"elements": result + [{"name": "Buttons", "type": "Row", "place": {"from": "bottom", "distance": _of([0, 36]), "size": _of([920, 84])}, "settings": {"gap": roundi(40 * unit), "align": "center"}, "children": row}]}

# Several screens which lead to each other.
func several(kinds: Array) -> Dictionary:
	screens = kinds
	var result := {}
	for kind in kinds: result[kind] = make(kind)
	return result

func _of(lengths: Array) -> Array: return lengths.map(func(length): return length * unit)
static func _put(item: Dictionary, place: Dictionary) -> Dictionary: return item.merged({"place": place}, true)
func _shade(color: String) -> Dictionary: return {"name": "Shade", "type": "Box", "place": WHOLE, "settings": {"color": color}}

func _text(name: String, text: String, letters: int, place: Dictionary, align := "center") -> Dictionary:
	var settings := {"text": text, "align": [align, "center"], "font_size": roundi(letters * unit), "color": "#ffffff"}
	if not font.is_empty(): settings.font = font
	return {"name": name, "type": "Text", "place": place, "settings": settings}

func _title(text: String) -> Dictionary: return _text("Title", text, 56, {"from": "top", "stretch": "x", "margin": _of([60, 60]), "distance": _of([0, 30]), "size": _of([0, 83])})

# The node has the size of the button, so that it is changed in the 2D view.
func _button(name: String, text: String, type: String, more := {}) -> Dictionary: return {"name": name, "type": type, "settings": {"sizing": "Fit Node", "text": text}.merged(more)}
func _back() -> Dictionary: return _button("Back", "戻る", "BackButton")
func _below(item: Dictionary, side: float) -> Dictionary: return _put(item, {"from": "bottom", "distance": _of([side, 36]), "size": _of([440, 84])})

func _title_buttons() -> Array:
	var result := [_button("Start", "話を選ぶ", "OpenScreenButton", {"screen": "Books"}) if "Books" in screens else _button("Start", "はじめから", "StartButton")]
	return result + _leading(TITLE_BUTTONS) + [_button("Quit", "終了", "QuitButton")]

func _menu_buttons() -> Array: return [_button("Back", "続ける", "BackButton")] + _leading(MENU_BUTTONS) + [_button("Title", "タイトルへ", "TitleButton", {"question": LEAVE_QUESTION})]

func _leading(texts: Dictionary) -> Array:
	var result := []
	for name in texts:
		if name not in screens: continue
		var item := _button(name, texts[name], "OpenScreenButton", {"screen": name})
		if name == "Load": item.settings.needs_bookmark = true
		result.append(item)
	return result

# A title and its buttons below each other, in the middle of the screen.
func _column(title: String, buttons: Array) -> Array:
	var head := 132.0 + 90.0 if not title.is_empty() else 0.0
	var top := -(head + buttons.size() * 104.0 - 20.0) * 0.5
	var result := []
	if not title.is_empty(): result.append(_text("Title", title, 88, {"from": "center", "stretch": "x", "margin": _of([60, 60]), "distance": _of([0, top + 66.0]), "size": _of([0, 132])}))
	for i in buttons.size(): result.append(_put(buttons[i], {"from": "center", "distance": _of([0, top + head + i * 104.0 + 42.0]), "size": _of([520, 84])}))
	return result

# Two columns, or one below the other on a tall screen.
func _settings() -> Array:
	var columns := 2 if size[0] >= size[1] else 1
	var room: float = size[0] / unit - 120.0
	var gap := minf(96.0, room - 2.0 * 610.0) if columns == 2 else 0.0
	var width := minf(520.0, (room - gap) / columns - 224.0)
	var whole := width + 224.0
	var result := []
	for i in SETTINGS.size():
		var item: Array = SETTINGS[i]
		var left := -(whole * columns + gap) * 0.5 + (whole + gap) * (i / 6 if columns == 2 else 0)
		var top := 137.0 + 131.0 * (i % 6 if columns == 2 else i)
		# A slider has its value above it.
		var tall: bool = item[2].ends_with("Slider")
		var settings: Dictionary = item[3].duplicate()
		if item[2] == "VolumeSlider": settings.kind = item[0]
		var name := _text(item[0] + "Name", item[1], 32, {"from": "top", "distance": _of([left + 100.0, top]), "size": _of([200, 121])}, "start")
		# A longer name, as in another language, takes a second line.
		name.settings.wrap = true
		result.append(name)
		result.append({"name": item[0], "type": item[2], "place": {"from": "top", "distance": _of([left + 224.0 + width * 0.5, top if tall else top + 21.0]), "size": _of([width, 121 if tall else 79])}, "settings": settings})
	return result
