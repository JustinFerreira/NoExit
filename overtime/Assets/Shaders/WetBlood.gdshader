shader_type spatial;
// Wet liquid marks (blood puddles, handprints, drips). Unshaded so they still
// show in the dark, with a faked glossy look: deep colour where it pools,
// a lighter thin edge, slow ripples and a reflection of the ceiling above.
render_mode unshaded, blend_mix, cull_disabled;

uniform vec4 albedo : source_color = vec4(0.5, 0.02, 0.02, 0.95);
uniform sampler2D mask : source_color, hint_default_white, filter_linear_mipmap;
uniform float gloss = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float m = texture(mask, UV).a;
	float thick = smoothstep(0.2, 0.9, m);
	vec3 col = albedo.rgb * mix(1.25, 0.75, thick);
	// ripples: tilt the normal along the gradient of a slowly drifting noise
	vec2 p = UV * 7.0 + vec2(TIME * 0.04, TIME * 0.03);
	float n0 = vnoise(p);
	vec2 g = vec2(vnoise(p + vec2(0.06, 0.0)) - n0, vnoise(p + vec2(0.0, 0.06)) - n0) / 0.06;
	vec3 n = normalize(NORMAL + (TANGENT * g.x + BINORMAL * g.y) * 0.18);
	// reflection of the ceiling (blotchy light) and a torch-like highlight
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, n), 0.0)).xyz;
	float env = smoothstep(0.45, 0.75, vnoise(r.xz / (abs(r.y) + 0.35) * 1.6)) * smoothstep(-0.1, 0.4, r.y);
	float spec = pow(max(dot(n, normalize(vec3(0.2, 0.5, 1.0) + VIEW)), 0.0), 40.0);
	float fres = pow(1.0 - max(dot(n, VIEW), 0.0), 4.0);
	float edge = smoothstep(0.1, 0.4, m) * (1.0 - smoothstep(0.4, 0.75, m));
	ALBEDO = col + (env * 0.6 + spec * 0.6 + fres * 0.35 + edge * 0.15) * gloss * vec3(1.0, 0.82, 0.78);
	ALPHA = m * albedo.a;
}
