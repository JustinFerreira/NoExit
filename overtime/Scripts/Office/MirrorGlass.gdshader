// No Exit - Overtime Studios
// A pane of reflecting glass (Mirror.gd with corner > 0): the mirror
// camera's picture, flipped left to right, tinted, with rounded corners
// and an opacity to fade it in and out. `gaps`: up to two strips across
// (UV.x from-to pairs, -1 = none) left clear - a car's pillars.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, depth_draw_opaque;

uniform sampler2D reflection : source_color, filter_linear;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 size = vec2(1.0);
uniform float corner = 0.2;
uniform float opacity = 1.0;
uniform vec4 gaps = vec4(-1.0);

void fragment() {
	ALBEDO = texture(reflection, vec2(1.0 - UV.x, UV.y)).rgb * tint.rgb;
	vec2 p = (UV - 0.5) * size;
	float r = corner * min(size.x, size.y);
	float d = length(max(abs(p) - (size * 0.5 - r), 0.0)) - r;
	float pillar = step(gaps.x, UV.x) * step(UV.x, gaps.y) + step(gaps.z, UV.x) * step(UV.x, gaps.w);
	ALPHA = (1.0 - smoothstep(-r * 0.25, 0.0, d)) * (1.0 - min(pillar, 1.0)) * opacity;
}
