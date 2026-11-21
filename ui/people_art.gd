class_name PeopleArt
extends RefCounted

const ATLAS = preload("res://art/people/islanders-v37.png")
static var cache = {}

static func texture(who: int, portrait: bool = false) -> Texture2D:
	var key = str(who)+str(portrait)
	if not cache.has(key):
		var crop = AtlasTexture.new()
		crop.atlas = ATLAS
		crop.region = Rect2(who*512+28,0,456,470 if portrait else 1024)
		crop.filter_clip = true
		cache[key] = crop
	return cache[key]

static func picture(who: int, extent: Vector2, portrait: bool = false) -> TextureRect:
	var image = TextureRect.new()
	image.texture = texture(who,portrait)
	image.custom_minimum_size = extent
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return image
