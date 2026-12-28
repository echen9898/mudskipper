extends Node2D
## Lights at dusk and night (context section 36, item 13): a warm lantern at
## each sailing boat's masthead, a flickering campfire ashore at a beach camp,
## a small white anchor light at a camp off rock. PointLight2D, so they shine
## through the CanvasModulate that darkens the board (presentation/daylight.gd).
##
## Each frame: set_light(j, at, kind) per boat, then set_dark(amount).

const KINDS := {
	"lantern": [Color(1.0, 0.82, 0.5), 0.55, 1.1],  # colour, scale, energy
	"fire": [Color(1.0, 0.55, 0.22), 1.1, 1.5],
	"anchor": [Color(0.9, 0.95, 1.0), 0.35, 0.9],
}

var _lights: Array[PointLight2D] = []
var _kinds: Array[String] = []
var _dark := 0.0
var _t := 0.0
static var _tex: Texture2D


## A soft round glow, made once.
static func _glow() -> Texture2D:
	if _tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 128
		t.height = 128
		_tex = t
	return _tex


## Where boat j's light goes and what it is, from how play or replay places
## the boat: [kind, world px]. at: the boat's drawn position; rest: from
## BoardView.rest_for; racing: not finished.
static func lamp_for(view: Node, board: RefCounted, at: Vector2, rest: Array, site: int, racing: bool) -> Array:
	if not racing or rest[0] == "moored":
		return ["", at]
	if rest[0] == "camp":
		if view.camp_on_beach(site):
			# ponytail: Rules.DIRS copied as a literal, so this file needs no
			# preloads; it never changes. The view turns it to its facing
			return ["fire", at + view.dir_px(Vector2(_dir(board.campsites[site].land_dir))) * 0.9]
		return ["anchor", at + Vector2(0, -6)]
	return ["lantern", at + Vector2(0, -14)]


static func _dir(d: int) -> Vector2i:
	return [Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1)][d]


## Boat j's light: kind "lantern", "fire", "anchor" or "" (none), at `at`
## (world px).
func set_light(j: int, at: Vector2, kind: String) -> void:
	while _lights.size() <= j:
		var l := PointLight2D.new()
		l.texture = _glow()
		l.blend_mode = Light2D.BLEND_MODE_ADD
		add_child(l)
		_lights.append(l)
		_kinds.append("")
	_lights[j].position = at
	_kinds[j] = kind


## How dark it is, 0 (day) to 1 (night): lights fade in with dusk.
func set_dark(amount: float) -> void:
	_dark = amount


func _process(delta: float) -> void:
	_t += delta
	for j in _lights.size():
		var l := _lights[j]
		var k: String = _kinds[j]
		l.visible = k != "" and _dark > 0.01
		if not l.visible:
			continue
		var look: Array = KINDS[k]
		l.color = look[0]
		var flicker := 1.0
		if k == "fire":
			flicker = 0.85 + 0.15 * sin(_t * 11.0 + j) * sin(_t * 7.3 + 2.0 * j)
		l.texture_scale = look[1] * (0.95 + 0.05 * flicker)
		l.energy = look[2] * _dark * flicker
