extends Control

# The clock belongs to the title screen. A resize changes only the framing,
# so a fold never restarts the story or skips to another shot.
const DURATION = 7.0
const ART = [
	preload("res://art/intro/v0.35/seed.png"),
	preload("res://art/intro/v0.35/bridge.png"),
	preload("res://art/intro/v0.35/city.png")]
const PORTRAIT_ART = [
	preload("res://art/intro/v0.35/seed-portrait.png"),
	preload("res://art/intro/v0.35/bridge-portrait.png"),
	preload("res://art/intro/v0.35/city-portrait.png")]
const PAINT = preload("res://ui/intro_art.gdshader")
const STARTS = [0.0,1.95,4.05]
const ENDS = [2.35,4.45,DURATION]
var time = 0.0
var scene_number = 0
var portrait = false
var painting = ShaderMaterial.new()
var artwork = TextureRect.new()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	painting.shader = PAINT
	artwork.texture = ART[0]
	artwork.material = painting
	artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	artwork.mouse_filter = MOUSE_FILTER_IGNORE
	artwork.show_behind_parent = true
	add_child(artwork)
	artwork.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(update_frame)
	update_frame()

func seek(seconds: float) -> void:
	time = clampf(seconds,0.0,DURATION)
	if is_node_ready(): update_frame()

func framing(texture: Texture2D, shot: int) -> Rect2:
	var extent = texture.get_size()
	var progress = smoothstep(STARTS[shot],ENDS[shot],time)
	var zoom = lerpf(1.0,1.065,progress) if shot < 2 else lerpf(1.045,1.0,progress)
	var scale_factor = maxf(size.x/extent.x,size.y/extent.y)*zoom
	var visible = size/(extent*scale_factor)
	var center = Vector2(0.5,0.52)
	if shot == 1 and not portrait: center.x = 0.55
	if shot == 2 and not portrait: center.x = 0.60
	var origin = (center-visible*0.5).clamp(Vector2.ZERO,Vector2.ONE-visible)
	return Rect2(origin,visible)

func update_frame() -> void:
	if size.x <= 0 or size.y <= 0: return
	portrait = size.x/size.y < 1.1
	scene_number = 2 if time >= ENDS[1] else (1 if time >= ENDS[0] else 0)
	var next_scene = mini(scene_number+1,2)
	var blend = smoothstep(STARTS[next_scene],ENDS[scene_number],time) if next_scene != scene_number else 0.0
	var pictures = PORTRAIT_ART if portrait else ART
	painting.set_shader_parameter("image_a",pictures[scene_number])
	painting.set_shader_parameter("image_b",pictures[next_scene])
	for item in [["a",scene_number],["b",next_scene]]:
		var crop = framing(pictures[item[1]],item[1])
		painting.set_shader_parameter("crop_"+item[0],Vector4(crop.position.x,crop.position.y,crop.size.x,crop.size.y))
		painting.set_shader_parameter("shot_"+item[0],item[1])
		painting.set_shader_parameter("progress_"+item[0],smoothstep(STARTS[item[1]],ENDS[item[1]],time))
	painting.set_shader_parameter("blend",blend)
	painting.set_shader_parameter("clock",time)
	painting.set_shader_parameter("aspect",size.aspect())
	painting.set_shader_parameter("menu_reveal",smoothstep(5.9,6.85,time))
	queue_redraw()

func _draw() -> void:
	if size.x <= 0 or size.y <= 0: return
	var warmth = 1.0-smoothstep(1.6,2.2,time) if time < 2.4 else smoothstep(4.5,5.7,time)
	var fade = smoothstep(0.0,0.5,time)*(1.0-smoothstep(6.25,DURATION,time))
	if fade <= 0.0: return
	var scale_factor = minf(size.x,size.y)/600.0
	# Small rising flecks catch the sunlight, then become the city's fireflies.
	for i in range(14):
		var phase = fposmod(i*0.618+time*0.055,1.0)
		var x = size.x*(0.12+0.76*fposmod(i*0.381+sin(time*0.7+i)*0.025,1.0))
		var y = size.y*(0.90-phase*0.70)
		var point = Vector2(x,y)
		var alpha = warmth*fade*sin(phase*PI)*0.55
		draw_circle(point,5*scale_factor,Color(1.0,0.78,0.32,alpha*0.12))
		draw_circle(point,1.7*scale_factor,Color(1.0,0.9,0.57,alpha))
