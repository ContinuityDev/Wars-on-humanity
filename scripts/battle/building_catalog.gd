class_name BuildingCatalog
extends RefCounted

const PATHS: PackedStringArray = [
	"res://data/buildings/arrow_tower.tres",
	"res://data/buildings/wall.tres",
	"res://data/buildings/gold_mine.tres",
	"res://data/buildings/barracks.tres",
]

const BASE_PATH := "res://data/buildings/base.tres"


static func load_base() -> BuildingData:
	if ResourceLoader.exists(BASE_PATH):
		var res := load(BASE_PATH)
		if res is BuildingData:
			return res
	return null



static func load_all() -> Array[BuildingData]:
	var out: Array[BuildingData] = []
	for p in PATHS:
		if ResourceLoader.exists(p):
			var res := load(p)
			if res is BuildingData:
				out.append(res)
	return out


static func by_id(id: String) -> BuildingData:
	for b in load_all():
		if b.building_id == id:
			return b
	return null
