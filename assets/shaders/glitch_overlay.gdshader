shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform float intensity = 0.0;
uniform float seed = 0.0;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float fast_t = floor(TIME * 24.0) + seed * 13.0;
	float band = floor(uv.y * 28.0);
	float n = hash21(vec2(band, fast_t));
	// Horizontale Slice-Verschiebung in zufaelligen Baendern
	float gate = step(0.72, hash21(vec2(band * 1.7, floor(TIME * 14.0) + seed)));
	uv.x += (n - 0.5) * 0.14 * intensity * gate;
	// Seltene groessere Block-Jumps
	vec2 block = floor(uv * vec2(6.0, 22.0));
	float block_jump = step(0.965, hash21(block + floor(TIME * 10.0) + seed * 3.0));
	uv.x += (hash21(block + 3.1) - 0.5) * 0.10 * intensity * block_jump;
	// RGB-Split
	float ca = 0.010 * intensity;
	vec3 col;
	col.r = texture(screen_texture, uv + vec2(ca, 0.0)).r;
	col.g = texture(screen_texture, uv).g;
	col.b = texture(screen_texture, uv - vec2(ca, 0.0)).b;
	// Weisse Stoerstreifen
	float stripe = step(0.988, hash21(vec2(floor(uv.y * 160.0), floor(TIME * 30.0) + seed)));
	col = mix(col, vec3(1.0), stripe * 0.35 * intensity);
	// Dunkle Scan-Cuts
	float cuts = step(0.992, hash21(vec2(floor(uv.y * 90.0), floor(TIME * 20.0) + seed * 2.0)));
	col *= 1.0 - cuts * 0.25 * intensity;
	COLOR = vec4(col, 1.0);
}
