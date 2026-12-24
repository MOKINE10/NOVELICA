extends Control
## Status texts of 放課後スキップ. The Book owns the choice, the waits and the routes.
@onready var book: NovelicaBook = $"../../.."
@onready var prompt: Label = $Prompt

func _ready() -> void:
	$Restart.pressed.connect(_restart)

func _restart() -> void:
	book.variables.clear()
	book.play()

func _process(_delta: float) -> void:
	var section := book.get_current_section()
	var segment := section.get_current_segment() if section else null
	var action: String = segment.waiting.get("action", "") if segment else ""
	if section:
		$Progress.text = "SEGMENT   %02d  /  %02d" % [section.current_index + 1, section.seek_count()]
	if action == "Wait Click":
		prompt.text = "クリックで進む   ▶"
	elif action == "Wait Input":
		prompt.text = "選ぶ前に、バーで先へ進んでみよう"
	elif section and section.fading_out():
		prompt.text = "BGM と時計の音が消えたら、次の朝へ"
	elif book.completed:
		prompt.text = "おしまい　／　バーで戻ると選び直せるよ"
	else:
		prompt.text = ""
