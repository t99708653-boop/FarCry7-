shader_type spatial;
render_mode cull_back;

uniform sampler2D grass_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float wet = 0.0;
varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = NORMAL;
}

void fragment() {
	vec2 uv = wpos.xz;
	vec3 g = texture(grass_tex, uv * 0.22).rgb * texture(grass_tex, uv * 0.031).rgb * 1.35;
	vec3 d = texture(dirt_tex, uv * 0.28).rgb;
	vec3 r = texture(rock_tex, vec2(uv.x + wpos.y, uv.y) * 0.09).rgb;
	vec3 t = mix(g, d, COLOR.a);
	t = mix(t, r, smoothstep(0.1, 0.35, 1.0 - wnorm.y));
	ALBEDO = COLOR.rgb * t * 1.0 * (1.0 - wet * 0.25);
	ROUGHNESS = 0.95 - wet * 0.4;
}
