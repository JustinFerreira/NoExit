// Convex safety mirror glass (ConvexMirror.gd): each point shows what the
// view bounces off the dome there, looked up in the mirror camera's picture.
// The rim (low on the dome) keeps the sign's own texture.
shader_type spatial;

uniform sampler2D reflection : source_color, filter_linear, repeat_disable;
uniform sampler2D frame_tex : source_color, filter_linear_mipmap;
uniform mat3 world_to_cam;
uniform vec3 centre;
uniform float tan_half = 3.73;
uniform float rim_y = 8.0;
uniform vec3 tint = vec3(0.88, 0.9, 0.92);

varying vec3 w_pos;
varying float local_y;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	local_y = VERTEX.y;
}

void fragment() {
	if (local_y < rim_y) {
		ALBEDO = texture(frame_tex, UV).rgb;
		ROUGHNESS = 0.6;
	} else {
		vec3 n = normalize(w_pos - centre);
		vec3 i = normalize(w_pos - CAMERA_POSITION_WORLD);
		vec3 c = world_to_cam * reflect(i, n);
		float ahead = max(-c.z, 0.05);
		vec2 uv = vec2(0.5) + vec2(c.x, -c.y) / (ahead * tan_half * 2.0);
		// darker toward the edge, where the glass turns away
		float edge = 1.0 - pow(1.0 - clamp(dot(-i, n), 0.0, 1.0), 4.0) * 0.6;
		ALBEDO = vec3(0.0);
		ROUGHNESS = 0.15;
		SPECULAR = 0.6;
		EMISSION = texture(reflection, clamp(uv, vec2(0.0), vec2(1.0))).rgb * tint * edge;
	}
}
