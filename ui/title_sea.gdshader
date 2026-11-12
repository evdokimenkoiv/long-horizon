shader_type canvas_item;
render_mode unshaded;

uniform sampler2D island : source_color, filter_linear;
uniform vec4 island_rect;
uniform float reveal : hint_range(0.0, 1.0) = 1.0;
uniform float aspect = 1.0;

void fragment() {
	vec2 p = UV;
	vec2 local = (p - island_rect.xy) / island_rect.zw;
	vec2 art_uv = (local - 0.5) / mix(1.23, 1.0, reveal) + 0.5;
	vec2 edge = min(art_uv, 1.0 - art_uv);
	float mask = smoothstep(0.0, 0.075, min(edge.x, edge.y));
	vec3 picture = texture(island, clamp(art_uv, vec2(0.0), vec2(1.0))).rgb;
	// The painted turquoise water fades into the menu sea at the edge of the island.
	float water = smoothstep(0.12,0.38,min(picture.g,picture.b)-picture.r);
	mask *= 1.0 - water * (1.0 - smoothstep(0.02,0.27,min(edge.x,edge.y)));
	vec3 deep = vec3(0.045, 0.16, 0.21);
	vec3 lagoon = vec3(0.12, 0.65, 0.65);
	float band = exp(-5.0 * abs(p.y - (island_rect.y + island_rect.w * 0.47)));
	vec3 sea = mix(deep, lagoon, band);
	float wake = sin(110.0 * p.y + sin(19.0 * p.x) + reveal * 2.0);
	sea += 0.035 * smoothstep(0.84, 1.0, wake) * band;
	vec3 scene = mix(sea, picture, mask);
	// The lighthouse sits on the harbour front of the painted atlas.
	vec2 beam = (local - vec2(0.698, 0.517)) * vec2(1.5, 1.0);
	float angle = mix(-0.60, 0.25, reveal);
	vec2 dir = vec2(cos(angle), sin(angle));
	float along = dot(beam, dir);
	float spread = abs(dot(beam, vec2(-dir.y,dir.x)));
	float lamp = smoothstep(0.0, 0.035, along) * (1.0 - smoothstep(0.03, 0.56, along));
	lamp *= 1.0 - smoothstep(0.008, 0.012 + max(0.0,along)*0.22, spread);
	float dawn = smoothstep(0.0, 0.93, reveal);
	scene *= mix(vec3(0.27,0.41,0.55), vec3(1.0), dawn);
	scene += vec3(1.0,0.80,0.34) * lamp * (1.0 - dawn);
	if (aspect > 1.28) scene = mix(deep, scene, smoothstep(0.16, 0.52, p.x));
	vec2 mark = aspect > 1.28 ? vec2(0.89,0.13) : vec2(0.80,0.19);
	vec2 compass = (p-mark)*vec2(max(aspect,1.0),max(1.0/aspect,1.0));
	float radius = length(compass);
	float ring = 1.0 - smoothstep(0.0008,0.003,abs(radius-0.077));
	float theta = atan(compass.y,compass.x+0.00001);
	float points = pow(abs(cos(theta*2.0)),12.0);
	float ray = 1.0 - smoothstep(0.003,0.006,radius-0.015-0.075*points);
	scene = mix(scene,vec3(1.0,0.78,0.42),0.40*ring + 0.64*ray);
	COLOR = vec4(scene, 1.0);
}
