extends Control
## Game-side input for 放課後スキップ. The Book owns the wait and route conditions.
@onready var book: NovelicaBook = $"../../.."
@onready var choices: Control = $Choices
@onready var prompt: Label = $Prompt

func _ready() -> void:
	$Choices/Skip.pressed.connect(_choose.bind(true))
	$Choices/Stay.pressed.connect(_choose.bind(false))
	$Restart.pressed.connect(_restart)

func _choose(skip: bool) -> void:
	book.variables.skip = skip
	book.variables.decided = true
	choices.hide()

func _restart() -> void:
	book.variables.clear()
	book.play()

func _process(_delta: float) -> void:
	var section := book.get_current_section()
	var segment := section.get_current_segment() if section else null
	var action: String = segment.waiting.get("action", "") if segment else ""
	choices.visible = action == "Wait Until" and not book.variables.get("decided", false)
	if section:
		$Progress.text = "SEGMENT   %02d  /  %02d" % [section.current_index + 1, section.seek_count()]
	if action == "Wait Click":
		prompt.text = "クリックで進む   ▶"
	elif choices.visible:
		prompt.text = "選ぶ前に、バーで先へ進んでみよう"
	elif section and section.fading_out():
		prompt.text = "BGM と時計の音が消えたら、次の朝へ"
	elif book.completed:
		prompt.text = "おしまい　／　別のルートは「最初から」で"
	else:
		prompt.text = ""
