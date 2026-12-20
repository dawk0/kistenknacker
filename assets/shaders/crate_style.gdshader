shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform int style = 0;
uniform vec2 resolution = vec2(660.0, 660.0);

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// Chroma-Key-Hintergrund (reines Gruen) -> 0 = Hintergrund, 1 = Kiste.
float obj_mask(vec4 t) {
	return smoothstep(0.20, 0.45, distance(t.rgb, vec3(0.0, 1.0, 0.0)));
}

vec3 glow_sample(vec2 uv) {
	vec4 t = texture(screen_texture, uv);
	return t.rgb * obj_mask(t);
}

float edge_strength(vec2 uv, vec4 center, float cm) {
	vec2 px = 1.0 / resolution;
	float cl = luma(center.rgb) * cm;
	float e = 0.0;
	vec4 n;
	float nm;
	n = texture(screen_texture, uv + vec2(px.x * 1.7, 0.0));
	nm = obj_mask(n);
	e = max(e, abs(luma(n.rgb) * nm - cl));
	e = max(e, abs(nm - cm) * 1.6);
	n = texture(screen_texture, uv - vec2(px.x * 1.7, 0.0));
	nm = obj_mask(n);
	e = max(e, abs(luma(n.rgb) * nm - cl));
	e = max(e, abs(nm - cm) * 1.6);
	n = texture(screen_texture, uv + vec2(0.0, px.y * 1.7));
	nm = obj_mask(n);
	e = max(e, abs(luma(n.rgb) * nm - cl));
	e = max(e, abs(nm - cm) * 1.6);
	n = texture(screen_texture, uv - vec2(0.0, px.y * 1.7));
	nm = obj_mask(n);
	e = max(e, abs(luma(n.rgb) * nm - cl));
	e = max(e, abs(nm - cm) * 1.6);
	return e;
}

vec3 style_comic(vec4 tex, vec2 px, float obj, float e, vec2 uv) {
	// Sonniges Halbton-Gelb mit Speed-Rays
	vec3 bg = vec3(1.0, 0.83, 0.16);
	vec2 p = (uv - 0.5) * resolution;
	float ang = atan(p.y, p.x);
	float rays = smoothstep(0.35, 0.65, sin(ang * 18.0) * 0.5 + 0.5);
	bg = mix(bg, vec3(1.0, 0.95, 0.52), rays * 0.42);
	vec2 gb = fract((px + vec2(px.y, -px.x) * 0.35) / 18.0) - 0.5;
	float bdots = smoothstep(0.34, 0.20, length(gb));
	bg = mix(bg, vec3(1.0, 0.50, 0.20), bdots * 0.40);
	vec3 c = tex.rgb;
	c = mix(vec3(luma(c)), c, 1.9);
	c = clamp(c, 0.0, 1.0);
	c = floor(c * 4.0 + 0.5) / 4.0;
	vec2 g = fract(px / 9.0) - 0.5;
	float dots = smoothstep(0.32, 0.12, length(g));
	c = mix(c, c * 0.55, dots * smoothstep(0.65, 0.16, luma(c)) * 0.7);
	vec3 out_c = mix(bg, c, obj);
	out_c = mix(out_c, vec3(0.065, 0.02, 0.115), smoothstep(0.16, 0.46, e));
	float b = min(min(px.x, resolution.x - px.x), min(px.y, resolution.y - px.y));
	if (b < 10.0) {
		out_c = vec3(0.065, 0.02, 0.115);
	} else if (b < 17.0) {
		out_c = vec3(1.0, 0.97, 0.92);
	}
	return out_c;
}

vec3 style_pencil(vec4 tex, vec2 px, float obj, float e, vec2 uv) {
	// Skizzenpapier + Graphit + Schraffur
	float grain = vnoise(px * 0.25) * 0.6 + vnoise(px * 1.2) * 0.4;
	vec3 paper = vec3(0.955, 0.925, 0.865) * (0.92 + 0.12 * grain);
	vec2 pp = uv - 0.5;
	paper *= 1.0 - dot(pp, pp) * 0.35;
	vec3 c = paper;
	if (obj > 0.01) {
		float l = luma(tex.rgb);
		float dark = 1.0 - l;
		float h1 = smoothstep(0.55, 0.85, sin((px.x + px.y) * 0.55) * 0.5 + 0.5);
		float h2 = smoothstep(0.55, 0.85, sin((px.x - px.y) * 0.55) * 0.5 + 0.5);
		float hatch = max(h1 * smoothstep(0.22, 0.80, dark), h2 * smoothstep(0.45, 0.95, dark));
		float val = clamp(l * 1.18 - hatch * 0.58 + (grain - 0.5) * 0.16, 0.04, 1.0);
		vec3 cc = mix(vec3(0.12, 0.11, 0.15), paper, val);
		c = mix(paper, cc, obj);
	}
	c = mix(c, vec3(0.05, 0.04, 0.07), smoothstep(0.15, 0.52, e) * 0.95);
	float b = min(min(px.x, resolution.x - px.x), min(px.y, resolution.y - px.y));
	if (b < 12.0) {
		c = mix(c, vec3(0.15, 0.13, 0.17), 0.55);
	}
	return c;
}

vec3 style_pixel(vec2 px, vec2 uv) {
	// Low-Res-Raster + 5-Stufen-Palette + Sunset-Sky + Pixel-Boden
	vec2 cells = vec2(132.0);
	vec2 puv = (floor(uv * cells) + 0.5) / cells;
	vec2 cpx = floor(uv * cells);
	vec4 t2 = texture(screen_texture, puv);
	float om = obj_mask(t2);
	float band = floor(puv.y * 6.0) / 6.0;
	vec3 bg = mix(vec3(0.28, 0.74, 1.0), vec3(0.99, 0.63, 0.86), band);
	if (puv.y > 0.78) {
		float chk = mod(cpx.x + cpx.y, 2.0);
		bg = mix(vec3(0.45, 0.28, 0.85), vec3(0.33, 0.18, 0.68), chk);
	} else if (puv.y < 0.3) {
		float star = step(0.985, hash21(cpx));
		bg = mix(bg, vec3(1.0, 0.98, 0.9), star);
	}
	if (om > 0.5) {
		vec3 c = t2.rgb;
		c = mix(vec3(luma(c)), c, 1.35);
		c = floor(clamp(c, 0.0, 1.0) * 5.0 + 0.5) / 5.0;
		vec2 cell = 1.0 / cells;
		float amin = min(
			min(obj_mask(texture(screen_texture, puv + vec2(cell.x, 0.0))), obj_mask(texture(screen_texture, puv - vec2(cell.x, 0.0)))),
			min(obj_mask(texture(screen_texture, puv + vec2(0.0, cell.y))), obj_mask(texture(screen_texture, puv - vec2(0.0, cell.y)))));
		if (amin < 0.5) {
			c = vec3(0.07, 0.045, 0.13);
		}
		return c;
	}
	return bg;
}

vec3 style_neon(vec4 tex, vec2 px, float obj, float e, vec2 uv) {
	// Synthwave-Panel + RGB-Split + Bloom + Scanlines
	vec3 bg = mix(vec3(0.06, 0.02, 0.16), vec3(0.17, 0.03, 0.32), uv.y);
	float grid = max(step(0.97, fract(px.x / 44.0)), step(0.96, fract(px.y / 44.0)));
	bg += vec3(0.20, 0.55, 0.95) * grid * 0.28;
	float rad = length((uv - vec2(0.5, 0.62)) * vec2(1.0, 1.25));
	bg += vec3(0.80, 0.22, 0.62) * smoothstep(0.55, 0.0, rad) * 0.40;
	vec2 ca = vec2(3.0 / resolution.x, 0.0);
	vec4 tr = texture(screen_texture, uv + ca);
	vec4 tb = texture(screen_texture, uv - ca);
	vec3 c;
	c.r = tr.r * obj_mask(tr);
	c.g = tex.g;
	c.b = tb.b * obj_mask(tb);
	c = mix(vec3(luma(c)), c, 1.4);
	vec2 r = vec2(5.0) / resolution;
	vec3 glow = vec3(0.0);
	glow += glow_sample(uv + vec2(r.x, 0.0));
	glow += glow_sample(uv + vec2(-r.x, 0.0));
	glow += glow_sample(uv + vec2(0.0, r.y));
	glow += glow_sample(uv + vec2(0.0, -r.y));
	glow += glow_sample(uv + vec2(r.x, r.y) * 0.7);
	glow += glow_sample(uv + vec2(-r.x, r.y) * 0.7);
	glow += glow_sample(uv + vec2(r.x, -r.y) * 0.7);
	glow += glow_sample(uv + vec2(-r.x, -r.y) * 0.7);
	c += glow * 0.085;
	vec3 out_c = mix(bg, c, obj);
	out_c += vec3(0.55, 0.9, 1.0) * smoothstep(0.22, 0.65, e) * (1.0 - obj) * 0.45;
	out_c *= 0.88 + 0.12 * sin(px.y * 1.6);
	float b = min(min(px.x, resolution.x - px.x), min(px.y, resolution.y - px.y));
	if (b < 6.0) {
		out_c = mix(vec3(0.2, 0.9, 1.0), vec3(1.0, 0.3, 0.85), uv.x);
	}
	return out_c;
}

vec3 style_blueprint(vec4 tex, vec2 px, float obj, float e) {
	// Dunkles Blueprint-Panel mit Raster + Cyan-Linienzeichnung
	vec3 bg = vec3(0.045, 0.13, 0.29);
	float g_minor = max(step(0.962, fract(px.x / 26.0)), step(0.962, fract(px.y / 26.0)));
	float g_major = max(step(0.991, fract(px.x / 130.0)), step(0.991, fract(px.y / 130.0)));
	bg = mix(bg, vec3(0.11, 0.33, 0.58), g_minor * 0.35);
	bg = mix(bg, vec3(0.23, 0.60, 0.88), g_major * 0.45);
	float b = min(min(px.x, resolution.x - px.x), min(px.y, resolution.y - px.y));
	if (b < 16.0) {
		bg = mix(bg, vec3(0.03, 0.08, 0.18), 0.65);
	} else if (b < 21.0) {
		bg = mix(bg, vec3(0.50, 0.82, 1.0), 0.85);
	}
	vec3 out_c = bg;
	if (obj > 0.02) {
		float l = luma(tex.rgb);
		float lines = clamp(smoothstep(0.42, 0.80, l) * 0.42 + smoothstep(0.22, 0.62, e), 0.0, 1.0);
		vec3 fill = vec3(0.05, 0.19, 0.42);
		vec3 ink = mix(vec3(0.20, 0.62, 0.95), vec3(0.80, 0.98, 1.0), lines);
		vec3 c = mix(fill, ink, clamp(0.32 + lines * 0.78, 0.0, 1.0));
		out_c = mix(bg, c, obj);
	}
	return out_c;
}

vec3 style_holo(vec4 tex, vec2 px, float obj, float e, vec2 uv) {
	// Dunkles Sternenfeld + Regenbogen-Irideszenz + Scanlines
	vec3 bg = mix(vec3(0.05, 0.02, 0.18), vec3(0.15, 0.04, 0.35), uv.y);
	float st = step(0.997, hash21(floor(px / 3.0))) * (0.5 + 0.5 * sin(TIME * 2.0 + hash21(floor(px / 3.0)) * 20.0));
	bg += vec3(1.0, 0.85, 1.0) * st * 0.8;
	float grid = max(step(0.975, fract(px.x / 52.0)), step(0.97, fract(px.y / 52.0)));
	bg += vec3(0.35, 0.45, 0.95) * grid * 0.18;
	float l = luma(tex.rgb);
	float hue = fract(uv.x * 0.6 + uv.y * 0.35 + TIME * 0.08 + l * 0.25);
	vec3 rainbow = 0.5 + 0.5 * cos(6.28318 * (hue + vec3(0.0, 0.33, 0.67)));
	vec3 c = mix(tex.rgb, rainbow * (0.55 + 0.8 * l), 0.42);
	c *= 0.88 + 0.12 * sin(px.y * 1.7 + TIME * 3.0);
	c += vec3(0.25, 0.6, 0.9) * smoothstep(0.25, 0.7, e) * 0.4;
	vec3 out_c = mix(bg, c, obj);
	out_c += vec3(0.35, 0.65, 1.0) * smoothstep(0.28, 0.75, e) * (1.0 - obj) * 0.4;
	out_c *= 0.9 + 0.1 * sin(px.y * 1.5 + TIME * 2.0);
	float b = min(min(px.x, resolution.x - px.x), min(px.y, resolution.y - px.y));
	if (b < 6.0) {
		out_c = mix(vec3(0.45, 0.90, 1.0), vec3(0.82, 0.45, 1.0), uv.x * 0.5 + uv.y * 0.5);
	}
	return out_c;
}

void fragment() {
	vec2 px = SCREEN_UV * resolution;
	vec4 tex = texture(screen_texture, SCREEN_UV);
	float obj = obj_mask(tex);
	float e = edge_strength(SCREEN_UV, tex, obj);
	vec3 c = tex.rgb;
	if (style == 1) {
		c = style_comic(tex, px, obj, e, SCREEN_UV);
	} else if (style == 2) {
		c = style_pencil(tex, px, obj, e, SCREEN_UV);
	} else if (style == 3) {
		c = style_neon(tex, px, obj, e, SCREEN_UV);
	} else if (style == 4) {
		c = style_pixel(px, SCREEN_UV);
	} else if (style == 5) {
		c = style_blueprint(tex, px, obj, e);
	} else if (style == 7) {
		c = style_holo(tex, px, obj, e, SCREEN_UV);
	}
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
