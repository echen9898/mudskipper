shader_type canvas_item;
// Hides the parts of a sprite (a boat) that baked land stands in front of.
// depth.png holds, per land pixel, the board row a boat must be south of to
// be drawn over it (tools/bake_map.py).

uniform sampler2D depth_tex : filter_nearest;
uniform vec2 at;  // the node's origin in map pixels
uniform float row;  // the boat's board row (block b spans b..b+1) plus the margin
// the opposite: show only the parts land hides (a campsite seen through the
// land in front of it, section 39 H)
uniform bool behind = false;
varying vec2 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	ivec2 size = textureSize(depth_tex, 0);
	ivec2 p = clamp(ivec2(floor(at + local)), ivec2(0), size - 1);
	vec4 d = texelFetch(depth_tex, p, 0);
	float land_row = (round(d.r * 255.0) * 256.0 + round(d.g * 255.0)) / 1000.0;
	// 0.11 rows = the 0.3 m slack the lab allows
	if ((land_row > row + 0.11) != behind) {
		COLOR.a = 0.0;
	}
}
