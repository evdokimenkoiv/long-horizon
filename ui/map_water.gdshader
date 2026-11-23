shader_type canvas_item;
render_mode unshaded;

uniform sampler2D island : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 atlas_rect;
uniform vec2 view_size;

void fragment() {
	vec2 local = (UV - atlas_rect.xy) / atlas_rect.zw;
	vec2 edge = min(local, 1.0 - local);
	float shore = min(edge.x, edge.y);
	vec3 paint = texture(island, clamp(local, vec2(0.0), vec2(1.0))).rgb;

	// Match the painted shallows, then deepen the water out toward the margins.
	vec2 distance_out = max(-edge, vec2(0.0)) * atlas_rect.zw * view_size;
	float depth = smoothstep(0.0, 230.0, length(distance_out));
	vec3 sea = mix(vec3(0.16, 0.80, 0.78), vec3(0.10, 0.58, 0.65), depth);
	vec2 paper = (UV - atlas_rect.xy) * view_size;
	float wave = sin(paper.y * 0.32 + 0.9 * sin(paper.x * 0.061));
	float strokes = smoothstep(0.90, 1.0, wave) * smoothstep(0.38, 0.93,
			sin(paper.x * 0.11 + floor(paper.y / 20.0) * 2.4));
	sea += vec3(0.07, 0.08, 0.07) * strokes;

	// Feather water at the illustration boundary while keeping inked land intact.
	float water = smoothstep(0.12, 0.36, min(paint.g, paint.b) - paint.r);
	float blend = mix(smoothstep(-0.001, 0.004, shore), smoothstep(0.0, 0.12, shore), water);
	vec3 scene = mix(sea, paint, blend);
	const float radius = 12.0;
	vec2 corner = abs((UV - 0.5) * view_size) - (view_size * 0.5 - radius);
	float frame = length(max(corner, vec2(0.0))) + min(max(corner.x, corner.y), 0.0) - radius;
	COLOR = vec4(scene, 1.0 - smoothstep(-1.0, 0.0, frame));
}
