@tool
extends RefCounted
const GodotAssets = preload("res://Runtime/Godot/Text/GodotAssets.gd")

# Type names in the files. Only instantiate these known scripts. Older works name
# them by the original paths.
const DATA_SCRIPTS := {
	"CharacterDatabase": preload("res://Runtime/Godot/Character/CharacterDatabase.gd"),
	"CharacterProfile": preload("res://Runtime/Godot/Character/CharacterProfile.gd"),
	"CharacterMaterial": preload("res://Runtime/Godot/Character/CharacterMaterial.gd"),
	"UiControl": preload("res://Runtime/Godot/UI/UiControl.gd"),
	"res://Character/CharacterDatabase.gd": preload("res://Runtime/Godot/Character/CharacterDatabase.gd"),
	"res://Character/CharacterProfile.gd": preload("res://Runtime/Godot/Character/CharacterProfile.gd"),
	"res://Character/CharacterMaterial.gd": preload("res://Runtime/Godot/Character/CharacterMaterial.gd"),
	"res://UI/UiControl.gd": preload("res://Runtime/Godot/UI/UiControl.gd"),
}
var error := ""
# {script: settings}. Asking an object for its properties is slow, and a Book has
# thousands of them. Objects of one script store the same settings, so one is
# enough. Kept only as long as this object, since scripts change in the editor.
var _stored := {}
var _typed := {}

func fail(message: String) -> void:
	if error.is_empty(): error = message

func properties(object: Object, excluded: Array = []) -> Dictionary:
	var result := {}
	for key in _names(object):
		if key not in excluded: result[key] = _encode_field(key, object.get(key), 0)
	return result

# The settings of its script which are saved.
func _names(object: Object) -> Array:
	var script: Script = object.get_script()
	if not _stored.has(script):
		_stored[script] = object.get_property_list().filter(func(p): return p.usage & PROPERTY_USAGE_STORAGE and p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE).map(func(p): return p.name)
	return _stored[script]

# {name: property} of everything which is saved. What a node saves also depends
# on its place in the tree.
func _saved(object: Object) -> Dictionary:
	var script: Script = object.get_script()
	if script != null and _typed.has(script): return _typed[script]
	var result := {}
	for p in object.get_property_list():
		if p.usage & PROPERTY_USAGE_STORAGE: result[p.name] = p
	if script != null and object is Resource: _typed[script] = result
	return result

# A setting which holds a place as text keeps it as seen from Assets.
func _encode_field(key: String, value: Variant, depth: int) -> Variant:
	return GodotAssets.stored_path(value) if key in GodotAssets.PATH_FIELDS and value is String else encode(value, depth)

func encode(value: Variant, depth := 0) -> Variant:
	if depth > 32:
		fail("Resource nesting is too deep or cyclic.")
		return null
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING: return value
		TYPE_FLOAT:
			if not is_finite(value): fail("Non-finite number cannot be saved.")
			return value
		TYPE_STRING_NAME: return {"$type":"StringName", "value":str(value)}
		TYPE_NODE_PATH: return {"$type":"NodePath", "value":str(value)}
		TYPE_VECTOR2: return {"$type":"Vector2", "value":[value.x,value.y]}
		TYPE_VECTOR2I: return {"$type":"Vector2i", "value":[value.x,value.y]}
		TYPE_COLOR: return {"$type":"Color", "value":[value.r,value.g,value.b,value.a]}
		TYPE_ARRAY, TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY, TYPE_PACKED_COLOR_ARRAY, TYPE_PACKED_VECTOR2_ARRAY, TYPE_PACKED_STRING_ARRAY:
			var items := []
			for item in value: items.append(encode(item,depth+1))
			return {"$type":type_string(typeof(value)),"value":items} if typeof(value)!=TYPE_ARRAY else items
		TYPE_DICTIONARY:
			if _is_audio(value):
				value = value.duplicate()
				value.asset = GodotAssets.stored_path(value.asset)
			var result := {}
			var pairs := []
			var plain := true
			for key in value:
				if not key is String: plain=false
				result[str(key)] = encode(value[key],depth+1)
				pairs.append([encode(key,depth+1),encode(value[key],depth+1)])
			if not plain: return {"$type":"Dictionary","value":pairs}
			return result
		TYPE_OBJECT:
			if not value is Resource:
				fail("Unsupported object: " + str(value))
				return null
			var script: Script = value.get_script()
			var type_id: Variant = DATA_SCRIPTS.find_key(script) if script != null else null
			if type_id != null:
				var data := {}
				for key in _names(value): data[key] = _encode_field(key, value.get(key), depth+1)
				return {"$type":"DataResource","script":type_id,"properties":data}
			if not value.resource_path.is_empty() and not "::" in value.resource_path:
				return {"$type":"Asset","path":GodotAssets.stored_path(value.resource_path)}
			if script != null:
				fail("Save this custom Resource as an asset first: " + script.resource_path)
				return null
			var data := {}
			for p in value.get_property_list():
				if p.usage & PROPERTY_USAGE_STORAGE and p.name not in ["resource_path","resource_name","resource_local_to_scene","script"]:
					data[p.name] = encode(value.get(p.name),depth+1)
			return {"$type":"Resource","class":value.get_class(),"properties":data}
	fail("Unsupported value type: " + type_string(typeof(value)))
	return null

static func _is_audio(value: Dictionary) -> bool:
	return value.has("track") and value.has("action") and value.get("asset") is String

func decode(value: Variant, depth := 0) -> Variant:
	if depth > 32:
		fail("Resource nesting exceeds 32 levels.")
		return null
	if value is Array:
		var result := []
		for item in value: result.append(decode(item,depth+1))
		return result
	if not value is Dictionary: return value
	if not value.has("$type"):
		var result := {}
		for key in value: result[key] = decode(value[key],depth+1)
		if _is_audio(result): result.asset = GodotAssets.runtime_path(result.asset)
		return result
	var v: Variant = value.get("value")
	match value["$type"]:
		"Vector2", "Vector2i", "Color":
			var count := 4 if value["$type"]=="Color" else 2
			if not v is Array or v.size()!=count:
				fail("Invalid vector/color.")
				return null
			for number in v:
				if not (number is float or number is int):
					fail("Invalid vector/color component.")
					return null
			if count==4: return Color(v[0],v[1],v[2],v[3])
			return Vector2(v[0],v[1]) if value["$type"]=="Vector2" else Vector2i(v[0],v[1])
		"NodePath", "StringName":
			if not v is String: fail("Invalid string value."); return null
			return NodePath(v) if value["$type"]=="NodePath" else StringName(v)
		"Dictionary":
			if not v is Array: fail("Invalid Dictionary entries."); return null
			var result := {}
			for pair in v:
				if not pair is Array or pair.size()!=2: fail("Invalid Dictionary entry."); return null
				result[decode(pair[0],depth+1)] = decode(pair[1],depth+1)
			if _is_audio(result): result.asset = GodotAssets.runtime_path(result.asset)
			return result
		"PackedByteArray", "PackedInt32Array", "PackedInt64Array", "PackedFloat32Array", "PackedFloat64Array", "PackedColorArray", "PackedVector2Array", "PackedStringArray":
			if not v is Array: fail("Invalid packed array."); return null
			var items: Array=decode(v,depth+1)
			var type: String=value["$type"]
			for item in items:
				var valid := (item is String if type=="PackedStringArray" else (item is Color if type=="PackedColorArray" else (item is Vector2 if type=="PackedVector2Array" else (item is float or item is int))))
				if not valid:
					fail("Invalid packed array item."); return null
			match type:
				"PackedByteArray": return PackedByteArray(items)
				"PackedInt32Array": return PackedInt32Array(items)
				"PackedInt64Array": return PackedInt64Array(items)
				"PackedFloat32Array": return PackedFloat32Array(items)
				"PackedFloat64Array": return PackedFloat64Array(items)
				"PackedColorArray": return PackedColorArray(items)
				"PackedVector2Array": return PackedVector2Array(items)
				"PackedStringArray": return PackedStringArray(items)
		"Asset":
			var path := GodotAssets.runtime_path(value.get("path", ""))
			if not path.begins_with("res://") or not ResourceLoader.exists(path):
				fail("Missing asset: " + path); return null
			return load(path)
		"DataResource", "Resource":
			var object: Resource
			if value["$type"]=="DataResource":
				var path: String = value.get("script", "")
				if path not in DATA_SCRIPTS: fail("Unsupported data script: " + path); return null
				object = DATA_SCRIPTS[path].new()
			else:
				var name: String = value.get("class", "")
				if not ClassDB.can_instantiate(name) or not ClassDB.is_parent_class(name,"Resource") or ClassDB.is_parent_class(name,"Script"):
					fail("Unsupported Resource class: " + name); return null
				object = ClassDB.instantiate(name)
			apply(object,value.get("properties",{}),depth+1)
			return object
	fail("Unknown value type: " + str(value["$type"]))
	return null

func apply(object: Object, data: Variant, depth := 0) -> void:
	if not data is Dictionary: fail("Properties must be an object."); return
	var properties := _saved(object)
	for key in data:
		if not properties.has(key) or key in ["script","resource_path"]:
			fail("Unknown property: " + key); return
		var value: Variant = decode(data[key],depth+1)
		if not error.is_empty(): return
		if key in GodotAssets.PATH_FIELDS and value is String: value = GodotAssets.runtime_path(value)
		var expected: int = properties[key].type
		if expected==TYPE_ARRAY:
			if not value is Array: fail("Expected array: " + key); return
			var typed: Array = object.get(key).duplicate()
			if typed.is_typed():
				for item in value:
					if item != null and (typeof(item)!=typed.get_typed_builtin() or (item is Object and typed.get_typed_script()!=null and item.get_script()!=typed.get_typed_script())):
						fail("Invalid array item: " + key); return
			typed.assign(value)
			object.set(key,typed)
		else:
			if expected==TYPE_INT and value is float and value!=floor(value): fail("Expected integer: " + key); return
			if typeof(value)!=expected and not (expected in [TYPE_INT,TYPE_FLOAT] and typeof(value) in [TYPE_INT,TYPE_FLOAT]) and not (expected==TYPE_OBJECT and value==null):
				fail("Invalid property type: " + key); return
			if value is Resource and not str(properties[key].class_name).is_empty() and not value.is_class(properties[key].class_name):
				fail("Invalid resource type: " + key); return
			object.set(key,value)
