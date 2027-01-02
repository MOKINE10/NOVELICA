extends RefCounted
# What tests look at inside of the nodes of NOVELICA. When one of these names
# changes, only this file follows. Tests use what is public where there is a way,
# then these, and the private name itself only for what a single test looks at.

# --- Elements of a UI or a screen

static func button(element: Object) -> Button: return element._button_node
static func slider(element: Object) -> Range: return element._slider
static func readout(element: Object) -> Label: return element._readout
static func field(input: Object) -> Control: return input._field
static func submit(input: Object) -> Button: return input._submit
static func dropdown(input: Object) -> Button: return input._box_node
static func frame(element: Object) -> Control: return element._outer
# The entries of a list of bookmarks, Books or pictures.
static func cards(list: Object) -> Variant: return list._cards
static func scroll(list: Object) -> ScrollContainer: return list._scroll
# The buttons of the PlaybackButtons.
static func pause(buttons: Object) -> Button: return buttons._pause
static func next(buttons: Object) -> Button: return buttons._next
static func previous(buttons: Object) -> Button: return buttons._previous

# --- Objects of a Block, and their texts

static func content(object: Object) -> Control: return object._obj_child
static func quake_offset(object: Object) -> Vector2: return object._quake_offset
static func quake_rest(object: Object) -> Vector2: return object._quake_initial_position
static func quaking(object: Object) -> bool: return object._is_quaking
static func sliding(object: Object) -> bool: return object._is_sliding
static func objects(block: Object) -> Array: return block._instances
static func paragraphs(text: Object) -> Array: return text._paragraphs
static func revealed(text: Object) -> Variant: return text._revealed

# --- A Book and its game

static func segment(book: Object) -> Node: return book._playing_segment()
static func block(book: Object) -> Node: return book._shown_block()
static func voices(book: Object) -> Object: return book._voices
static func busy(game: Object) -> bool: return game._busy
static func dialog(game: Object) -> Node: return game._dialog
static func music(game: Object) -> Variant: return game._music

# --- The editor

static func play(timeline: Object) -> Button: return timeline._play
static func play_segment(timeline: Object) -> Variant: return timeline._play_segment()
static func stop_segment(timeline: Object) -> Variant: return timeline._stop_segment()
static func header(component: Object) -> Control: return component._header
static func select_path(picker: Object, path: Variant) -> Variant: return picker._select_path(path)
