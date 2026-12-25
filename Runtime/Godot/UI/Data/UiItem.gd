@tool
extends Resource
# One entry of a list in the settings of an element, for example a question of a
# form. UI.json has it as an object without the values nobody has changed.

# {property: script of its entries} of lists inside this one.
func lists() -> Dictionary: return {}

# With every value, as the runtime uses it.
func plain() -> Dictionary:
	var result := {}
	for p in get_property_list():
		if not (p.usage & PROPERTY_USAGE_STORAGE and p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE): continue
		var value: Variant = get(p.name)
		result[p.name] = plain_list(value) if lists().has(p.name) else value
	return result

static func plain_list(items: Array) -> Array:
	return items.filter(func(item): return item != null).map(func(item): return item.plain())
