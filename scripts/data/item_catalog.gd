class_name ItemCatalog
extends RefCounted
## Loads every ItemData under data/items/ for the demo bag.


static func load_all() -> Array[ItemData]:
	var items: Array[ItemData] = []
	var dir := DirAccess.open("res://data/items")
	if dir == null:
		return items
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".tres"):
			var path := "res://data/items/%s" % file_name
			var res := load(path)
			if res is ItemData:
				items.append(res)
		file_name = dir.get_next()
	dir.list_dir_end()
	items.sort_custom(func(a: ItemData, b: ItemData) -> bool:
		if a.slot == b.slot:
			return a.display_name < b.display_name
		return int(a.slot) < int(b.slot)
	)
	return items
