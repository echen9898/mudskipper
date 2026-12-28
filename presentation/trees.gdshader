shader_type canvas_item;
// The baked map's trees as sprites (context section 39, I): one MultiMesh
// quad per tree, its cell of trees.png picked per instance, swaying with the
// wind in whole pixels and hidden where land stands in front of it.
// INSTANCE_CUSTOM: (foot x, foot y in world px, cell, sort row).

uniform sampler2D depth_tex : filter_nearest;  // depth.png: land only
uniform vec2 origin;  // world px to map px (the margin)
uniform vec2 cell;  // px of a cell of trees.png
uniform vec2 pivot;  // where the foot falls in a cell
uniform float columns;  // cells per row of trees.png
// where the wind blows to, on screen, scaled by its strength (0 = calm)
uniform vec2 wind = vec2(0.0);
uniform float lean = 0.6;  // px the tops lean downwind, at full strength
uniform float sway = 0.9;  // px they swing about that
// land up to this many rows in front of the foot never hides a tree, so the
// ground it stands on doesn't nibble its outline
uniform float slack = 0.35;

varying vec2 foot;
varying float row;
varying vec2 cell_origin;

void vertex() {
	foot = INSTANCE_CUSTOM.xy;
	row = INSTANCE_CUSTOM.w;
	float k = INSTANCE_CUSTOM.z;
	cell_origin = vec2(mod(k, columns), floor(k / columns)) * cell;
}

void fragment() {
	vec2 px = floor(UV * cell);  // texel in the cell
	// 0 at the foot, 1 at the top; only the crown moves
	float h = clamp((pivot.y - px.y) / pivot.y, 0.0, 1.0);
	// gusts roll downwind across the forest, with a little per-tree jitter
	float jitter = fract(sin(dot(foot, vec2(12.9898, 78.233))) * 43758.547) * 1.5;
	float gust = sin(TIME * 1.4 - dot(foot, wind) * 0.02 + jitter) * 0.5 + 0.5;
	vec2 shift = round(wind * h * h * (lean + sway * gust));
	vec2 src = px - shift;
	vec4 c = vec4(0.0);
	if (src.x >= 0.0 && src.y >= 0.0 && src.x < cell.x && src.y < cell.y) {
		c = texelFetch(TEXTURE, ivec2(cell_origin + src), 0);
	}
	// land in front hides it; below the foot, the ground just in front of
	// the foot (18 px a row) doesn't
	ivec2 size = textureSize(depth_tex, 0);
	ivec2 p = clamp(ivec2(floor(foot + px - pivot + origin)), ivec2(0), size - 1);
	vec4 d = texelFetch(depth_tex, p, 0);
	float land_row = (round(d.r * 255.0) * 256.0 + round(d.g * 255.0)) / 1000.0;
	if (land_row > row + slack + max(0.0, px.y - pivot.y) / 18.0) {
		c.a = 0.0;
	}
	COLOR = c;
}
