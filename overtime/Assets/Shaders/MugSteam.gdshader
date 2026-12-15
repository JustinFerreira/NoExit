// No Exit - Steam off a hot mug (MugSteam.gd)
// One upright quad that turns to face the view, with a wavering wisp drawn
// on it: no particles and no textures, so it's cheap on web and phones.
// It's lit by the room (a dark office has dark steam), and fades out with
// distance before the mesh's visibility range cuts it off.
shader_type spatial;
render_mode skip_vertex_transform, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;

uniform float strength = 0.9;
uniform float fade_start = 5.0;
uniform float fade_end = 8.0;

varying float phase;
varying float near;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz));
	vec3 world = foot + (right * VERTEX.x + vec3(0.0, VERTEX.y, 0.0)) * length(MODEL_MATRIX[0].xyz);
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	// facing up, so the ceiling lamps light it whichever way you look
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	phase = fract(foot.x * 1.37 + foot.z * 2.11) * 6.28;
	near = 1.0 - smoothstep(fade_start, fade_end, distance(foot, CAMERA_POSITION_WORLD));
}

float wisp(float x, float h, float t, float p) {
	float sway = (sin(h * 6.0 - t * 1.5 + p) * 0.13 + sin(h * 11.0 - t * 2.2 + p * 1.7) * 0.05) * h;
	float width = mix(0.09, 0.22, h);
	float puffs = 0.6 + 0.4 * sin(h * 9.0 - t * 2.6 + p * 2.3);
	return smoothstep(width, 0.0, abs(x - sway)) * puffs;
}

void fragment() {
	float x = UV.x - 0.5;
	float h = 1.0 - UV.y;   // 0 at the coffee, 1 at the top
	float a = wisp(x + 0.05, h, TIME, phase) + 0.7 * wisp(x - 0.07, h, TIME * 0.8, phase + 2.4);
	ALBEDO = vec3(0.85, 0.86, 0.9);
	ALPHA = clamp(a, 0.0, 1.0) * smoothstep(0.0, 0.12, h) * (1.0 - smoothstep(0.35, 1.0, h)) * strength * near;
}
