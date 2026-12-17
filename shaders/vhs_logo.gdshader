shader_type canvas_item;
render_mode unshaded;
// VHS-/Hotline-Miami-Effekt für das Menü-Logo:
// RGB-Split, laufende Tracking-Bar, Scanlines, Flackern und kurze Glitch-Bänder.

uniform float glitch_strength : hint_range(0.0, 2.0) = 1.0;
uniform float aberration : hint_range(0.0, 4.0) = 1.0;
uniform float scan_opacity : hint_range(0.0, 1.0) = 0.16;

float vhs_hash(float n) {
	return fract(sin(n * 127.1 + 311.7) * 43758.5453123);
}

void fragment() {
	float t = TIME;
	vec2 uv = UV;
	// leichtes Tracking-Wobble
	uv.x += sin(t * 2.7 + uv.y * 14.0) * 0.0006 * glitch_strength;
	// seltener Glitch: für ~0.11 s werden zufällige Zeilenbänder horizontal verschoben
	float tick = floor(t * 9.0);
	float seed = vhs_hash(tick * 3.17);
	float shift = 0.0;
	if (seed > 0.90 && mod(tick, 2.0) < 1.0) {
		float row = floor(uv.y * 28.0);
		float rh = vhs_hash(row * 7.31 + tick * 5.7);
		if (rh > 0.62) {
			shift = (vhs_hash(row * 3.3 + tick) - 0.5) * 0.06 * glitch_strength;
		}
	}
	vec2 u = uv + vec2(shift, 0.0);
	vec4 base = texture(TEXTURE, u);
	vec2 ca = vec2(0.0016 * aberration * glitch_strength, 0.0);
	float r = texture(TEXTURE, u + ca).r;
	float b = texture(TEXTURE, u - ca).b;
	vec3 col = vec3(r, base.g, b);
	// Tracking-Bar wandert langsam von oben nach unten (heller Streifen)
	float bar_y = fract(t * 0.085);
	float d = abs(uv.y - bar_y);
	float bar = smoothstep(0.045, 0.0, d) * 0.06;
	col += vec3(bar, bar * 0.85, bar);
	// Scanlines
	float scan = sin(uv.y * 420.0);
	col *= 1.0 - scan_opacity * 0.35 * (0.5 + 0.5 * scan);
	// Flackern
	col *= 0.985 + 0.015 * sin(t * 43.0);
	COLOR = vec4(col, base.a) * COLOR;
}
