extends Node2D
## The lighthouses' lights at night (context section 39, G). The towers
## themselves are baked into the land (tools/bake_map.py renders 3D models
## of five Maine styles onto grass on headlands); the bake writes each lamp's
## world position to map.json, and BakedMap.lighthouses passes them here.
##
## Each lighthouse sweeps two opposite beams round over the water, as a
## rotating lens does: a soft, additive cone that fades with distance, turning
## in a level circle at the lamp's height, so it is squeezed by the camera's
## 34 degree elevation (an ellipse on screen). The lamp itself glows, and
## flashes as a beam swings past the viewer. All fade in with dusk (set_dark).

const GROUND_Y := 0.56  # as BoardView.GROUND_Y: a level circle's height on screen
const BEAM_COLOUR := Color(1.0, 0.94, 0.78)
const BEAM_ENERGY := 0.9
const BEAM_REACH := 3.0  # beam texture scale: the beam fades out about 380 px (12 blocks) from the lamp
const PERIODS: Array[float] = [7.0, 9.0, 6.0, 8.0, 10.0]  # seconds per turn, by style
const LAMP_ENERGY := 1.4
const FLASH := 1.6  # extra lamp energy at the moment a beam points at the viewer

var _beams: Array[Node2D] = []  # per lighthouse: the turning node holding its beam light
var _lamps: Array[PointLight2D] = []
var _halos: Array[PointLight2D] = []
var _periods: Array[float] = []
var _dark := 0.0
var _t := 0.0
static var _beam_tex: Texture2D


## Lights for the baked lighthouses.
##
## Args:
##	lighthouses: From BakedMap.lighthouses: per lighthouse a dictionary with
##		"style" (0..4) and "lamp" (world px).
func setup(lighthouses: Array) -> void:
	for n in get_children():  # set up again for another facing (section 39, J)
		n.queue_free()
	_beams.clear()
	_lamps.clear()
	_halos.clear()
	_periods.clear()
	for h: Dictionary in lighthouses:
		var at := Vector2(h.lamp[0], h.lamp[1])
		var style := int(h.style)
		var level := Node2D.new()  # the beam's level plane, as the camera sees it
		level.position = at
		level.scale = Vector2(1, GROUND_Y)
		add_child(level)
		var turn := Node2D.new()
		level.add_child(turn)
		var beam := PointLight2D.new()
		beam.texture = _beam()
		beam.texture_scale = BEAM_REACH
		beam.color = BEAM_COLOUR
		beam.blend_mode = Light2D.BLEND_MODE_ADD
		beam.energy = 0.0
		turn.add_child(beam)
		_beams.append(turn)
		_periods.append(PERIODS[style % PERIODS.size()])
		var halo := _glow_light(at, 0.9, Color(1.0, 0.9, 0.65))  # soft light on the ground round the tower
		var lamp := _glow_light(at, 0.14, Color(1.0, 0.95, 0.8))  # the lantern room itself
		_halos.append(halo)
		_lamps.append(lamp)


func _glow_light(at: Vector2, size: float, colour: Color) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = preload("res://presentation/night_lights.gd")._glow()
	l.position = at
	l.texture_scale = size
	l.color = colour
	l.blend_mode = Light2D.BLEND_MODE_ADD
	l.energy = 0.0
	add_child(l)
	return l


## Two opposite beams pointing along +x and -x from the texture's centre:
## narrow at the lamp, widening a little, soft at the edges, fading with
## distance (and dimmed in the first few px so the lamp isn't a blob).
static func _beam() -> Texture2D:
	if _beam_tex == null:
		var n := 256
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var c := (n - 1) * 0.5
		for y in n:
			for x in n:
				var v := Vector2(x - c, y - c)
				var r := v.length() / c
				var a := absf(v.angle())
				a = minf(a, PI - a)  # angle off either beam's axis
				var width := 0.05 + 0.07 * r  # half width, radians
				var k := exp(-pow(a / width, 2.0)) * pow(maxf(0.0, 1.0 - r), 1.6) * smoothstep(0.0, 0.08, r)
				img.set_pixel(x, y, Color(1, 1, 1, k))
		_beam_tex = ImageTexture.create_from_image(img)
	return _beam_tex


## How dark it is, 0 to 1: the lights fade in.
func set_dark(amount: float) -> void:
	_dark = amount


func _process(delta: float) -> void:
	_t += delta
	var on := _dark > 0.01
	for k in _beams.size():
		var turn := _beams[k]
		var beam := turn.get_child(0) as PointLight2D
		beam.visible = on
		_lamps[k].visible = on
		_halos[k].visible = on
		if not on:
			continue
		var a := fposmod(_t / _periods[k] + 0.37 * k, 1.0) * TAU
		turn.rotation = a
		# a beam points at the viewer (down the screen, +y) when a is PI/2 or 3PI/2
		var flash := pow(absf(sin(a)), 24.0)
		beam.energy = BEAM_ENERGY * _dark
		_lamps[k].energy = (LAMP_ENERGY + FLASH * flash) * _dark
		_halos[k].energy = (0.35 + 0.4 * flash) * _dark
