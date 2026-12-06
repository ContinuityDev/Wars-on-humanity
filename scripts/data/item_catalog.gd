class_name ItemCatalog
extends RefCounted
## Loads every ItemData for the demo bag.
## Prefer an explicit path list so Web/PCK exports still find items
## (DirAccess listing of res:// is unreliable in some exports).

const ITEM_PATHS: PackedStringArray = [
	"res://data/items/amber_elixir.tres",
	"res://data/items/bandage.tres",
	"res://data/items/battle_axe.tres",
	"res://data/items/blue_ore.tres",
	"res://data/items/blue_potion.tres",
	"res://data/items/bone_flute.tres",
	"res://data/items/bow.tres",
	"res://data/items/bronze_helmet.tres",
	"res://data/items/chainmail_coif.tres",
	"res://data/items/coin_pouch.tres",
	"res://data/items/coins.tres",
	"res://data/items/crossbow.tres",
	"res://data/items/crown.tres",
	"res://data/items/crystal_cluster.tres",
	"res://data/items/crystal_staff.tres",
	"res://data/items/curved_dagger.tres",
	"res://data/items/dark_orb.tres",
	"res://data/items/feather_charm.tres",
	"res://data/items/gold_ingot.tres",
	"res://data/items/green_cloak.tres",
	"res://data/items/green_gem_ring.tres",
	"res://data/items/green_potion.tres",
	"res://data/items/herb_bundle.tres",
	"res://data/items/hourglass.tres",
	"res://data/items/iron_ingot.tres",
	"res://data/items/lantern.tres",
	"res://data/items/leather_belt.tres",
	"res://data/items/leather_boots.tres",
	"res://data/items/leather_satchel.tres",
	"res://data/items/leather_tome.tres",
	"res://data/items/logs.tres",
	"res://data/items/purple_gem_amulet.tres",
	"res://data/items/purple_ore.tres",
	"res://data/items/red_crystal_pendant.tres",
	"res://data/items/red_hood.tres",
	"res://data/items/red_potion.tres",
	"res://data/items/round_wooden_shield.tres",
	"res://data/items/rune_stone.tres",
	"res://data/items/sealed_scroll.tres",
	"res://data/items/skull_charm.tres",
	"res://data/items/spear.tres",
	"res://data/items/steel_chestplate.tres",
	"res://data/items/steel_gauntlet.tres",
	"res://data/items/sun_amulet.tres",
	"res://data/items/sword.tres",
	"res://data/items/warhammer.tres",
	"res://data/items/wooden_crate.tres",
	"res://data/items/wooden_totem.tres",
]


static func load_all() -> Array[ItemData]:
	var items: Array[ItemData] = []
	for path in ITEM_PATHS:
		if not ResourceLoader.exists(path):
			push_warning("ItemCatalog missing: %s" % path)
			continue
		var res := load(path)
		if res is ItemData:
			items.append(res)
	# Editor fallback: pick up any new .tres not yet listed.
	if OS.has_feature("editor"):
		_append_from_dir(items)
	items.sort_custom(func(a: ItemData, b: ItemData) -> bool:
		if a.kind != b.kind:
			return int(a.kind) < int(b.kind)
		if a.slot != b.slot:
			return int(a.slot) < int(b.slot)
		return a.display_name < b.display_name
	)
	return items


static func _append_from_dir(items: Array[ItemData]) -> void:
	var seen: Dictionary = {}
	for it in items:
		seen[it.item_id] = true
	var dir := DirAccess.open("res://data/items")
	if dir == null:
		return
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".tres"):
			var path := "res://data/items/%s" % file_name
			var res := load(path)
			if res is ItemData and not seen.has(res.item_id):
				items.append(res)
				seen[res.item_id] = true
		file_name = dir.get_next()
	dir.list_dir_end()


static func filter_kind(items: Array[ItemData], kind: ItemData.Kind) -> Array[ItemData]:
	var out: Array[ItemData] = []
	for it in items:
		if it.kind == kind:
			out.append(it)
	return out
