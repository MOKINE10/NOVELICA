@tool
extends HBoxContainer
# A length for all four sides, or one for each.
signal changed(value: Array)
# Those which show four although all are the same. {key: true}
static var _each := {}
var _value: Callable
var _key := ""
var _spins := []
var _names := []
var _all: CheckBox
var _setting := false

func setup(label: String, names: Array, value: Callable, key: String) -> void:
	_value = value
	_key = key
	_names = names
	var title := Label.new()
	title.text = label
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.size_flags_stretch_ratio = 0.5
	title.clip_text = true
	add_child(title)
	for i in 4:
		var spin := EditorSpinSlider.new()
		spin.min_value = 0
		spin.max_value = 200
		spin.allow_greater = true
		spin.step = 0.5 if label == "Padding" else 1.0
		spin.hide_slider = true
		spin.size_flags_horizontal = SIZE_EXPAND_FILL
		spin.custom_minimum_size.x = 36
		spin.value_changed.connect(_changed.bind(i))
		add_child(spin)
		_spins.append(spin)
	_all = CheckBox.new()
	_all.text = "Each"
	_all.tooltip_text = "One length for each side."
	_all.toggled.connect(func(on):
		if _setting: return
		if on: _each[_key] = true
		else:
			_each.erase(_key)
			var first: float = _spins[0].value
			if _uneven(_value.call()): changed.emit([first, first, first, first])
		update_property())
	add_child(_all)
	update_property()

static func _uneven(value: Array) -> bool: return value.any(func(v): return not is_equal_approx(v, value[0]))

func update_property() -> void:
	var value: Array = _value.call()
	var each: bool = _each.has(_key) or _uneven(value)
	_setting = true
	_all.button_pressed = each
	for i in 4:
		_spins[i].set_value_no_signal(value[i])
		_spins[i].visible = each or i == 0
		_spins[i].label = _names[i] if each else ""
	_setting = false

func _changed(to: float, index: int) -> void:
	if _setting: return
	var value: Array = _value.call().duplicate()
	if _all.button_pressed: value[index] = to
	else: value = [to, to, to, to]
	changed.emit(value)
