extends RefCounted

const P = preload("res://core/island_people.gd")
const ATLAS = preload("res://art/people/generation-76.png")

static func texture(i,adult):
	var piece = AtlasTexture.new()
	piece.atlas = ATLAS
	var left = [0,512,1000,1536]
	piece.region = Rect2(left[i],480,left[i+1]-left[i]-(6 if i==1 else 0),544) if adult else Rect2(i*512,0,512,480)
	piece.filter_clip = true
	return piece

static func picture(i,adult,extent):
	var img = TextureRect.new()
	img.texture = texture(i,adult)
	img.custom_minimum_size = Vector2(extent,extent)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	img.accessibility_name = GameText.message(P.CHILDREN[i])+" · "+GameText.message(P.CAREERS[i] if adult else "Детство")
	return img
