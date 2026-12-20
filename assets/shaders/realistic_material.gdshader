shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 tint : source_color = vec3(0.55, 0.32, 0.16);
uniform float woodiness = 1.0;
uniform float roughness_base = 0.58;
uniform float metallic = 0.0;

varying vec3 obj_pos;
varying vec3 obj_nrm;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	return mix(
		mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
		mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y),
		f.z);
}

float fbm3(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise3(p);
		p = p * 2.02 + vec3(1.7, 9.2, 3.1);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	obj_pos = VERTEX;
	obj_nrm = NORMAL;
}

void fragment() {
	vec3 p = obj_pos;
	// Holzfasern entlang der lokalen X-Achse, feine Maserung + Knoten
	float fibers = fbm3(vec3(p.x * 1.4, p.y * 9.0, p.z * 9.0));
	float fine = fbm3(vec3(p.x * 3.0, p.y * 24.0, p.z * 24.0));
	float knots = fbm3(p * 2.3 + vec3(4.2, 1.1, 7.7));
	float grain = smoothstep(0.24, 0.80, fibers * 0.7 + fine * 0.3);
	float streak = smoothstep(0.35, 0.75, fbm3(vec3(p.x * 0.9, p.y * 34.0, p.z * 2.2)));
	vec3 dark = tint * 0.36;
	vec3 light = mix(tint, vec3(0.86, 0.66, 0.42), 0.34);
	vec3 wood_col = mix(dark, light, clamp(grain * 0.85 + streak * 0.25 + knots * 0.12, 0.0, 1.0));
	wood_col *= 0.88 + 0.24 * fine;
	vec3 col = mix(tint, wood_col, woodiness);
	ALBEDO = col;
	ROUGHNESS = mix(0.26, clamp(roughness_base + (fine - 0.5) * 0.35 - streak * 0.12, 0.25, 0.95), woodiness);
	METALLIC = metallic;
	SPECULAR = 0.45;
	AO = clamp(1.0 - woodiness * 0.35 * (1.0 - grain), 0.0, 1.0);
	AO_LIGHT_AFFECT = 0.35;
}
