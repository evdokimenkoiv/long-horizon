shader_type canvas_item;
render_mode unshaded;

uniform sampler2D image_a : source_color, filter_linear_mipmap;
uniform sampler2D image_b : source_color, filter_linear_mipmap;
uniform vec4 crop_a = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 crop_b = vec4(0.0, 0.0, 1.0, 1.0);
uniform int shot_a = 0;
uniform int shot_b = 1;
uniform float progress_a = 0.0;
uniform float progress_b = 0.0;
uniform float blend = 0.0;
uniform float clock = 0.0;
uniform float aspect = 1.0;
uniform float menu_reveal = 0.0;

vec3 paint(sampler2D picture, vec2 at, int shot, float progress) {
	vec2 sample_at = at;
	if (shot == 0) {
		float leaves = (1.0-smoothstep(0.30,0.53,at.y)) * smoothstep(0.23,0.37,at.y);
		leaves *= 1.0-smoothstep(0.15,0.30,abs(at.x-0.5));
		sample_at.x += sin(clock*2.5+at.y*11.0)*0.0025*leaves;
	} else if (shot == 1) {
		float water = (1.0-smoothstep(0.12,0.28,at.x))*smoothstep(0.40,0.58,at.y);
		sample_at.x += sin(at.y*110.0-clock*2.8)*0.0015*water;
	}
	vec3 color = texture(picture,clamp(sample_at,vec2(0.002),vec2(0.998))).rgb;
	if (shot == 2) {
		// Amber windows light outward from the square. The faces keep their colour.
		float lamps = smoothstep(0.70,0.98,color.r)*smoothstep(0.28,0.58,color.g-color.b);
		lamps *= 1.0-smoothstep(0.39,0.56,at.y);
		float arrival = smoothstep(0.10,0.65,progress-abs(at.x-0.5)*0.25);
		vec3 unlit = color*vec3(0.38,0.49,0.66);
		color = mix(unlit,color,1.0-lamps*(1.0-arrival));
		color *= mix(vec3(0.72,0.79,0.91),vec3(1.0),smoothstep(0.0,0.72,progress));
	}
	return color;
}

void fragment() {
	vec2 first_uv = crop_a.xy + UV*crop_a.zw;
	vec2 next_uv = crop_b.xy + UV*crop_b.zw;
	vec3 art = paint(image_a,first_uv,shot_a,progress_a);
	if (blend > 0.0) {
		art = mix(art,paint(image_b,next_uv,shot_b,progress_b),blend);
	}
	float vignette = smoothstep(0.27,0.78,length(UV-vec2(0.5)));
	art *= 1.0-vignette*0.16;
	float shade = max(0.72*(1.0-smoothstep(0.02,0.30,UV.y)),0.82*smoothstep(0.69,1.0,UV.y));
	if (aspect > 1.28) {
		shade = 0.90*(1.0-smoothstep(0.12,0.57,UV.x));
	}
	art = mix(art,vec3(0.035,0.105,0.14),shade*menu_reveal);
	art *= mix(0.18,1.0,smoothstep(0.0,0.32,clock));
	COLOR = vec4(art,1.0);
}
