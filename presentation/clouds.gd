extends Node2D
## A few soft clouds drifting over the map with the wind (context section 36,
## item 18; reshaped in section 39 F): each cloud is many overlapping circles
## merged into one shape (a metaball field with a threshold), shaded once
## into a small pixel-art texture at setup: lit from the upper left (the side
## away from its shadow), a darker underside, a little noise breaking up
## four flat tones. Its shadow on the sea comes from the same field, offset
## and tinted. Clouds wrap round the map. Seeded, so a map always gets the
## same sky, and a flock of birds now and then (birds.gd, a child, so over
## the clouds). Call setup() once, set_wind() as the wind changes.

const COUNT := 6
const SPEED := 9.0  # px per second at zoom 1
const Birds := preload("res://presentation/birds.gd")
const BLOCK := Vector2(32, 18)  # as BoardView.BLOCK (no preload needed)
## the 8 compass steps, as Rules.DIRS (y down): N, NE, E, SE, S, SW, W, NW
const DIRS: Array[Vector2] = [Vector2(0, -1), Vector2(1, -1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(-1, 1), Vector2(-1, 0), Vector2(-1, -1)]
const TEXEL := 1  # world px per cloud texel, as the map's own pixels
const EDGE := 0.35  # field value at the cloud's edge
const SOFT := 0.18  # smooth-union sharpness, per px of dome height
const SHADOW_OFFSET := Vector2(40, 70)  # down and to the right, away from the sun
const SUN := Vector3(-0.6, -0.7, 0.4)  # towards the light, z out of the sea
## light to dark: the lit tops to the shaded underside, cool greys of the sea
const TONES: Array[Color] = [Color("9fb0cb"), Color("c6d2e3"), Color("e6edf5"), Color("ffffff")]
## per tone: the lit tops nearly solid, the shade thinner, so the light shows
## over bright land as well as dark sea
const ALPHAS: Array[float] = [0.8, 0.85, 0.9, 0.95]
const RIM_ALPHA := 0.5  # the outermost texels, so the outline isn't hard
const SHADOW := Color(0.05, 0.1, 0.2, 0.16)

var _area := Rect2()
var _clouds: Array = []  # [position, top-left offset, cloud texture, shadow texture]
var _vel := Vector2.ZERO
var _goal := Vector2.ZERO


## Clouds over a map of `size` px (with a margin to drift in from), seeded.
func setup(size: Vector2, seed_value: int) -> void:
	resize(size)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.07 * TEXEL
	noise.fractal_octaves = 2
	z_index = 980  # over the land, trees, lighthouses and boats (row * 10), under GHOST_Z and labels (section 40, 1)
	var birds := Birds.new()
	add_child(birds)
	birds.setup(seed_value + 1)
	for k in COUNT:
		var shaded := shade(puffs(rng), noise)
		var at := _area.position + Vector2(rng.randf() * _area.size.x, rng.randf() * _area.size.y)
		_clouds.append([at, shaded[0], ImageTexture.create_from_image(shaded[1]), ImageTexture.create_from_image(shaded[2])])


## The map's size in px changed (the view swung to a facing that swaps
## its sides, section 39, J): the clouds wrap round the new area.
func resize(size: Vector2) -> void:
	_area = Rect2(-Vector2(300, 220), size + Vector2(600, 440))


## One cloud's circles, [offset, radius] in px about its middle: a few big
## ones filling the middle and a ring of smaller ones round the edge, bigger
## along the top so it billows, round underneath too (no flat base).
static func puffs(rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	var w := rng.randf_range(35, 70)  # half-width
	var h := w * rng.randf_range(0.4, 0.55)  # half-height
	out.append([Vector2(0, -0.1 * h), 0.85 * h])  # the body: one in the middle, so no holes
	for j in rng.randi_range(4, 6):
		out.append([Vector2(rng.randf_range(-0.6, 0.6) * w, rng.randf_range(-0.3, 0.1) * h), rng.randf_range(0.6, 0.8) * h])
	for j in rng.randi_range(22, 32):  # the billows round the edge
		var a := rng.randf() * TAU
		var u := rng.randf_range(0.6, 0.9)
		var r := rng.randf_range(0.32, 0.55) * h * (1.0 + 0.5 * maxf(0.0, -sin(a)))
		out.append([Vector2(cos(a) * w * u, sin(a) * h * u), r])
	return out


## The merged cloud from its circles: [top-left offset in px, cloud image,
## shadow image], each image TEXEL px per texel. The outline is the circles'
## union, its necks filled by a metaball field (level EDGE); the light comes
## off a height map, a smooth union of a dome per circle, so the billows show
## as soft bumps without seams.
static func shade(circles: Array, noise: FastNoiseLite) -> Array:
	var lo := Vector2(INF, INF)
	var hi := -lo
	for p: Array in circles:
		lo = lo.min(p[0] - Vector2.ONE * p[1])
		hi = hi.max(p[0] + Vector2.ONE * p[1])
	lo -= Vector2.ONE * TEXEL * 2
	var w := int(ceil((hi.x - lo.x) / TEXEL)) + 2
	var h := int(ceil((hi.y - lo.y) / TEXEL)) + 2
	var field := PackedFloat32Array()
	field.resize(w * h)
	var domes := PackedFloat32Array()  # sum of exp(SOFT * dome height)
	domes.resize(w * h)
	for p: Array in circles:  # each circle adds (1 - d^2/r^2)^2 within its radius
		var c: Vector2 = (p[0] - lo) / TEXEL
		var r: float = p[1] / TEXEL
		for y in range(maxi(0, int(c.y - r)), mini(h, int(c.y + r) + 2)):
			for x in range(maxi(0, int(c.x - r)), mini(w, int(c.x + r) + 2)):
				var d2 := (Vector2(x, y) - c).length_squared() / (r * r)
				if d2 < 1.0:
					field[y * w + x] += (1.0 - d2) * (1.0 - d2)
					domes[y * w + x] += exp(SOFT * TEXEL * r * sqrt(1.0 - d2))
	var height := PackedFloat32Array()  # texels
	height.resize(w * h)
	for i in w * h:
		height[i] = log(domes[i]) / (SOFT * TEXEL) if domes[i] > 1.0 else 0.0
		if domes[i] > 0.0:
			field[i] = maxf(field[i], EDGE)  # inside a circle is inside the cloud
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var shadow := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var sun := SUN.normalized()
	var sun2 := Vector2(sun.x, sun.y).normalized() * 4.0 / TEXEL  # rim test, texels
	var q := 4 / TEXEL  # fold test span, texels
	var top := h
	var bottom := 0
	for i in w * h:
		if field[i] >= EDGE:
			top = mini(top, i / w)
			bottom = maxi(bottom, i / w)
	for y in h:
		for x in w:
			var v := field[y * w + x]
			if v < EDGE:
				continue
			var edge := _at(field, w, h, x - 1, y) < EDGE or _at(field, w, h, x + 1, y) < EDGE or _at(field, w, h, x, y - 1) < EDGE or _at(field, w, h, x, y + 1) < EDGE
			shadow.set_pixel(x, y, Color(SHADOW, SHADOW.a * (0.55 if edge else 1.0)))
			var gx := (_at(height, w, h, x + 1, y) - _at(height, w, h, x - 1, y)) * 0.5
			var gy := (_at(height, w, h, x, y + 1) - _at(height, w, h, x, y - 1)) * 0.5
			var n := Vector3(-gx, -gy, 1.0).normalized()
			var light := 0.3 + 0.8 * maxf(0.0, n.dot(sun))
			light -= 0.22 * clampf(float(y - top) / maxf(1.0, bottom - top), 0.0, 1.0)  # the underside in shade
			var crease := _at(height, w, h, x - q, y) + _at(height, w, h, x + q, y) + _at(height, w, h, x, y - q) + _at(height, w, h, x, y + q) - 4.0 * height[y * w + x]
			light -= 0.06 * TEXEL * maxf(0.0, crease)  # shade the folds between billows
			if _at(field, w, h, roundi(x + sun2.x), roundi(y + sun2.y)) < EDGE:
				light += 0.25  # rim on the sun side
			light += 0.15 * noise.get_noise_2d(x, y)
			var t := clampf(light, 0.0, 0.999) * (TONES.size() - 1) + 0.5
			var k := clampi(int(t), 0, TONES.size() - 1)
			img.set_pixel(x, y, Color(TONES[k], RIM_ALPHA if edge else ALPHAS[k]))
	return [lo, img, shadow]


## The field at texel (x, y), 0 outside the image.
static func _at(field: PackedFloat32Array, w: int, h: int, x: int, y: int) -> float:
	return field[y * w + x] if x >= 0 and y >= 0 and x < w and y < h else 0.0


## The wind, from source w (0 = N): clouds turn to drift away from it.
func set_wind(w: int) -> void:
	_goal = -(DIRS[w % 8] * BLOCK).normalized() * SPEED


func _process(delta: float) -> void:
	_vel = _vel.lerp(_goal, minf(1.0, delta * 0.5))
	for c: Array in _clouds:
		c[0] += _vel * delta
		c[0].x = _area.position.x + fposmod(c[0].x - _area.position.x, _area.size.x)
		c[0].y = _area.position.y + fposmod(c[0].y - _area.position.y, _area.size.y)
	queue_redraw()


func _draw() -> void:
	for c: Array in _clouds:  # shadows first, under every cloud
		var tex: Texture2D = c[3]
		draw_texture_rect(tex, Rect2((c[0] + c[1] + SHADOW_OFFSET).round(), tex.get_size() * TEXEL), false)
	for c: Array in _clouds:
		var tex: Texture2D = c[2]
		draw_texture_rect(tex, Rect2((c[0] + c[1]).round(), tex.get_size() * TEXEL), false)
