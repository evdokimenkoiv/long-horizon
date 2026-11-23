class_name GameArt
extends RefCounted

# A single object has a single illustration on the map and in every picker.
# Trim transparent margins at rendering time; keep source PNGs untouched.
const SOURCES = {
	"roads":preload("res://art/map/harvest-truck.png"),
	"power":preload("res://art/map/power-station-v2.png"),
	"school":preload("res://art/map/college-v2.png"),
	"repair":preload("res://art/map/workshop.png"),
	"work":preload("res://art/map/construction.png"),
	"port":preload("res://art/map/grain-boat.png"),
	"market":preload("res://art/map/market-stall.png"),
	"family":preload("res://art/map/market-family.png")}
static var cache = {}

static func get_icon(key: String) -> Texture2D:
	if not cache.has(key):
		var source: Texture2D = SOURCES[key]
		var picture = source.get_image()
		if picture.is_compressed(): picture.decompress()
		var cropped = AtlasTexture.new()
		cropped.atlas = source
		cropped.region = picture.get_used_rect()
		cropped.filter_clip = true
		cache[key] = cropped
	return cache[key]
