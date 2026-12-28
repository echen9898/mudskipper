'''Island and water style experiments on a generated board (exploration code).

Renders one close-view window of the board several ways, as one sculpted
height field per variant instead of stacked slab tiles, then composites water,
trees, boats and the game grid in numpy.

Usage, from the repo root:
	godot --headless --path . -s tools/dump_board.gd -- --seed=1 --out=$PWD/art/_style_lab/board_seed1.json
	uv run python art/_style_lab/lab.py [variant ...]
Writes art/_style_lab/out/<variant>.png and sheet.png.
'''
from collections.abc import Callable
from dataclasses import dataclass, replace
import importlib.util
import json
from pathlib import Path
import sys

import numpy as np
from PIL import Image, ImageDraw

from pixgen.camera import load_cameras
from pixgen.finish import _shift, colour
from pixgen.palette import load_palette
from pixgen.raster_mesh import Mesh, mesh_buffers, render_mesh
from pixgen.terrain import heightfield_tris, value_noise

HERE = Path(__file__).parent
ART = HERE.parent
ASSETS = ART.parent / "assets"
BLOCK_M = 3.2	# a block is 32 px wide at 10 px/m
FINE = 8	# height samples per block side
VIEW = (960, 540)
CENTRE = (31, 22)	# block the window centres on
WET_M = 0.35
# species: (model, palette, scales). Scales shrink the life-size models,
# which dwarfed the islands at full size
TREES = {
	"spruce": ("trees/spruce", "spruce-painterly", (0.45, 0.55, 0.65)),
	"fir": ("trees/balsam_fir", "fir-painterly", (0.45, 0.55, 0.65)),
	"white_pine": ("trees/white_pine", "white-pine-painterly", (0.6, 0.7)),
	"birch": ("trees/paper_birch", "birch-painterly", (0.5, 0.6)),
	"pitch_pine": ("trees/pitch_pine", "pitch-pine-painterly", (0.6, 0.75)),
}
TREE_CANVAS, TREE_PIVOT = (80, 112), (40, 102)
TREE_SHADES = (0.92, 1.0, 1.07)	# small brightness shifts, so neighbours differ
# light directions, from the scene towards the light (x east, y north, z up)
LIGHTS = {
	"front": (-0.55, -0.35, 0.76),	# art.json today: from the front left
	"back": (-0.5, 0.55, 0.8),	# from behind left: lit tops, shaded walls, shadows fall towards the viewer
}
# (shape, light, terrain palette) per variant
VARIANTS = {
	"ledges_front": ("ledges", "front", "terrain-summer"),
	"ledges_back": ("ledges", "back", "terrain-summer"),
	"rolling_back": ("rolling", "back", "terrain-summer"),
	"cliffs_back": ("cliffs", "back", "terrain-summer"),
	"cliffs_painterly": ("cliffs", "back", "terrain-painterly"),
	"ledges_painterly": ("ledges", "back", "terrain-painterly"),
	"mixed_painterly": ("mixed", "back", "terrain-painterly"),
	"mixed_painterly_front": ("mixed", "front", "terrain-painterly"),
}


def smooth(t: np.ndarray) -> np.ndarray:
	t = np.clip(t, 0, 1)
	return t * t * (3 - 2 * t)


def blur(a: np.ndarray, sigma: float) -> np.ndarray:
	'''Separable gaussian blur, edges clamped.'''
	r = int(3 * sigma) + 1
	k = np.exp(-0.5 * (np.arange(-r, r + 1) / sigma) ** 2)
	k /= k.sum()
	p = np.pad(a, r, mode="edge")
	p = np.apply_along_axis(lambda v: np.convolve(v, k, "valid"), 1, p)
	return np.apply_along_axis(lambda v: np.convolve(v, k, "valid"), 0, p)


def distance(mask: np.ndarray, step: float, limit: int) -> np.ndarray:
	'''Approximate distance from each False point to the nearest True point.

	Chamfer distance by repeated relaxation with 1 and sqrt(2) neighbour steps.
	'''
	d = np.where(mask, 0.0, 1e9)
	for _ in range(limit):
		p = np.pad(d, 1, constant_values=1e9)
		n = np.minimum.reduce([p[1:-1, :-2] + 1, p[1:-1, 2:] + 1, p[:-2, 1:-1] + 1, p[2:, 1:-1] + 1, p[:-2, :-2] + 1.414, p[:-2, 2:] + 1.414, p[2:, :-2] + 1.414, p[2:, 2:] + 1.414])
		d = np.minimum(d, n)
	return d * step


@dataclass
class Field:
	'''Height-field inputs on the fine grid, rows from far (north) to near.'''
	x: np.ndarray	# plane metres, east
	y: np.ndarray	# plane metres, north (away from the camera)
	sd: np.ndarray	# signed distance to the coast in metres, + on land
	n1: np.ndarray	# broad noise 0..1
	n2: np.ndarray	# fine noise 0..1


def build_field(board: dict, x0: float, y1: float, size: tuple[int, int] = (32, 33)) -> Field:
	'''Fine grid over a window plus a margin, from the board's land blocks.

	Args:
		board: Board JSON from tools/dump_board.gd.
		x0: Board x (block edges at whole numbers) of the window's left side.
		y1: Board y of the window's near (bottom) side.
		size: Window (width, height) in blocks.

	Returns:
		The field; plane x = 0 at x0 and y = 0 at y1.
	'''
	w, h = board["width"], board["height"]
	land = np.array(board["land"], float).reshape(h, w)
	fine = np.kron(land, np.ones((FINE, FINE)))
	fine = np.pad(fine, FINE * 4, constant_values=0)	# open sea beyond the map
	soft = blur(fine, 0.3 * FINE)
	# grid points at block-fraction positions; board y runs south
	bx = (np.arange(fine.shape[1]) - FINE * 4 + 0.5) / FINE
	by = (np.arange(fine.shape[0]) - FINE * 4 + 0.5) / FINE
	gx, gy = np.meshgrid(bx, by)
	wobble = (value_noise(gx * BLOCK_M, gy * BLOCK_M, 5, 11) - 0.5) * 0.25
	on = soft + wobble > 0.5
	step = BLOCK_M / FINE
	sd = distance(~on, step, 48) - distance(on, step, 48)
	sd = blur(sd, 1.0)
	# crop to the window with a margin; rows far to near
	keep_x = (bx > x0 - 2) & (bx < x0 + size[0])
	keep_y = (by > y1 - size[1]) & (by < y1 + 2)
	gx, gy, sd = gx[keep_y][:, keep_x], gy[keep_y][:, keep_x], sd[keep_y][:, keep_x]
	px, py = (gx - x0) * BLOCK_M, (y1 - gy) * BLOCK_M
	return Field(px, py, sd, value_noise(px, py, 14, 3), value_noise(px, py, 5, 4))


# --- island shapes -------------------------------------------------------
# each returns (height in metres, part name per grid point)


def granite_ledges(f: Field) -> tuple[np.ndarray, np.ndarray]:
	'''Maine ledge: a short granite riser at the water, then stepped terraces.'''
	t = np.maximum(f.sd - 0.8, 0) / 3.0 + (f.n1 - 0.5) * 1.4
	steps = np.floor(np.clip(t, 0, 2.99)) + smooth((np.mod(np.clip(t, 0, 2.99), 1) - 0.8) / 0.2)
	h = 1.3 * smooth(f.sd / 0.7) + 1.1 * steps + 0.25 * (f.n2 - 0.5) * smooth(f.sd / 2)
	h = np.where(f.sd < 0, f.sd * 0.6, h)
	parts = np.where(h > 2.0, np.where(f.n2 > 0.42, "forest", "meadow"), "meadow").astype(object)
	return h, parts


def rolling_green(f: Field) -> tuple[np.ndarray, np.ndarray]:
	'''Soft domes with sandy coves: gentle, A Short Hike-like.'''
	beachy = smooth((f.n2 - 0.45) / 0.15)
	shore = 0.5 * smooth(f.sd / (0.4 + 2.5 * beachy))
	h = shore + 3.6 * smooth(f.sd / 10) * (0.55 + 0.9 * f.n1)
	h = np.where(f.sd < 0, f.sd * 0.4, h)
	parts = np.where(h > 1.6, "forest", "meadow").astype(object)
	parts = np.where((h < 0.9) & (beachy > 0.5), "beach", parts)
	return h, parts


def bold_cliffs(f: Field) -> tuple[np.ndarray, np.ndarray]:
	'''Sheer granite walls with flat wooded tops: the most 3D.'''
	h = (2.8 + 1.4 * f.n1) * smooth(f.sd / 0.45) + 0.6 * (f.n2 - 0.5) * smooth(f.sd / 3)
	h = np.where(f.sd < 0, f.sd * 0.8, h)
	parts = np.where(f.n2 > 0.35, "forest", "meadow").astype(object)
	return h, parts


def ledges_and_cliffs(f: Field) -> tuple[np.ndarray, np.ndarray]:
	'''Bold cliffs on some stretches, granite ledges on others.

	Broad noise picks which, so a headland can be a cliff while the next cove
	steps down in ledges. A short blend keeps the joins from looking pasted.
	'''
	hl, pl = granite_ledges(f)
	hc, pc = bold_cliffs(f)
	w = smooth((value_noise(f.x, f.y, 18, 71) - 0.48) / 0.06)
	return hl * (1 - w) + hc * w, np.where(w > 0.5, pc, pl)


SHAPES: dict[str, Callable[[Field], tuple[np.ndarray, np.ndarray]]] = {
	"ledges": granite_ledges,
	"rolling": rolling_green,
	"cliffs": bold_cliffs,
	"mixed": ledges_and_cliffs,
}


def shore_kind(f: Field) -> tuple[np.ndarray, np.ndarray]:
	'''Weights 0..1 for beach and granite-slab stretches of coast.

	Broad noise along the coast picks the kind, so each stretch runs for a few
	blocks: about a third beach, a third slab, the rest the shape's own edge.
	'''
	k = value_noise(f.x, f.y, 12, 51)
	return smooth((k - 0.57) / 0.03), smooth((0.39 - k) / 0.03)


def vary_shore(f: Field, h: np.ndarray, parts: np.ndarray, force: np.ndarray | None = None) -> tuple[np.ndarray, np.ndarray]:
	'''Swaps the shape's edge for sand beaches and sloping slabs in places.

	- Beach: the shape steps back about 2 m behind a low sand ramp, and the
	  sea floor shelves gently.
	- Slab: Maine's sloping pink granite, a ramp of bare rock into the sea.

	Args:
		f: The field.
		h: Heights from a shape function.
		parts: Part names from the same shape function.
		force: Optional weight 0..1 per field point of a wide beach there,
			whatever the noise says: sand at least a block and a half deep
			(the game's start beach, context section 33).
	'''
	wb, ws = shore_kind(f)
	k = 1.0
	if force is not None:
		wb, ws = np.maximum(wb, force), ws * (1 - force)
		k = 1.0 + 1.0 * force	# ramp distances stretched: about 5 m of sand
	hb = h * smooth((f.sd - 2.5 * k) / (2.5 * k)) + 0.4 * smooth(f.sd / (3.0 * k))
	hb = np.where(f.sd < 0, f.sd * 0.25, hb)
	hs = np.minimum(h, 0.55 * f.sd + 0.35 * (f.n2 - 0.5) * smooth(f.sd / 1.5))
	hs = np.where(f.sd < 0, f.sd * 0.5, hs)
	out = h * (1 - wb - ws) + hb * wb + hs * ws
	parts = parts.copy()
	parts[(wb > 0.8) & (out < 0.8) & (f.sd < 3.5 * k)] = "beach"
	parts[(ws > 0.5) & (hs < h - 0.05) & (f.sd >= 0)] = "slab"
	return out, parts


def rock_tris(f: Field, h: np.ndarray, seed: int = 9, force: np.ndarray | None = None) -> list[tuple]:
	'''Low-poly boulders scattered along the shore, in and out of the water.

	Each is a jittered, sometimes stretched two-ring dome. They stay within
	about 2 m of the coast, so open water still reads as sailable. None where
	the forced beach weight (as for vary_shore()) is over 0.3; the random
	draws are unchanged, so rocks elsewhere stay put.
	'''
	rng = np.random.default_rng(seed)
	wb, ws = shore_kind(f)
	clump = value_noise(f.x, f.y, 7, 61)
	tris = list()
	for j in range(0, h.shape[0]):
		for i in range(0, h.shape[1]):
			sd = f.sd[j, i]
			if not -2.2 < sd < 0.8:
				continue
			# more on slabs and in clumps, few on beaches
			p = 0.07 * smooth((clump[j, i] - 0.45) / 0.25) * (1 + 2 * ws[j, i]) * (1 - 0.7 * wb[j, i])
			p = 0.0 if force is not None and force[j, i] > 0.3 else p
			if rng.random() > p:
				continue
			cx, cy = f.x[j, i] + rng.uniform(-0.2, 0.2), f.y[j, i] + rng.uniform(-0.2, 0.2)
			tris += boulder(rng, cx, cy, rng.uniform(0.25, 0.75) * (1.0 if sd < 0 else 0.7), h[j, i])
	return tris


def boulder(rng: np.random.Generator, cx: float, cy: float, r: float, ground: float) -> list[tuple]:
	'''One low-poly granite boulder of radius r (m) at plane point (cx, cy):
	a jittered, sometimes stretched two-ring dome from below the water or
	ground (height `ground` there) to its rounded top.'''
	tall = r * rng.uniform(0.7, 1.4)
	z0 = min(ground, 0.0) - 0.3
	top = max(ground, 0.0) + tall
	stretch, turn = rng.uniform(1.0, 1.8), rng.uniform(0, np.pi)
	n = int(rng.integers(5, 8))
	a = np.sort(rng.uniform(0, 2 * np.pi, n)) if rng.random() < 0.5 else np.linspace(0, 2 * np.pi, n, endpoint=False) + rng.uniform(0, 1)
	def ring(rad: float, z: float) -> list[tuple]:
		out = list()
		for ak in a:
			u, v = rad * stretch * np.cos(ak) * rng.uniform(0.85, 1.15), rad * np.sin(ak) * rng.uniform(0.85, 1.15)
			out.append((cx + u * np.cos(turn) - v * np.sin(turn), cy + u * np.sin(turn) + v * np.cos(turn), z))
		return out
	base, mid = ring(r, z0), ring(r * 0.75, z0 + (top - z0) * 0.7)
	apex = (cx + rng.uniform(-0.1, 0.1) * r, cy + rng.uniform(-0.1, 0.1) * r, top)
	tris = list()
	for k in range(n):
		q = (k + 1) % n
		tris.append((base[k], base[q], mid[q], "granite"))
		tris.append((base[k], mid[q], mid[k], "granite"))
		tris.append((mid[k], mid[q], apex, "granite"))
	return tris


def land_mesh(f: Field, h: np.ndarray, parts: np.ndarray, force: np.ndarray | None = None, rocks: list[tuple] | None = None) -> Mesh:
	'''Height field to a mesh; steep cells are bare granite, low ones weedy.
	force: optional forced beach weight, as for vary_shore() (no rocks there).
	rocks: optional extra boulder triangles (boulder()) to add.'''
	step = BLOCK_M / FINE
	cell = lambda a: (a[:-1, :-1] + a[1:, 1:] + a[:-1, 1:] + a[1:, :-1]) / 4
	slope = np.maximum(np.abs(np.diff(h, axis=1))[:-1], np.abs(np.diff(h, axis=0))[:, :-1]) / step
	cp = parts[:-1, :-1].copy()
	ch = cell(h)
	cp = np.where(slope > 1.1, "granite", cp)
	cp = np.where((ch < WET_M) & (cp == "granite"), "rockweed", cp)
	cp = np.where((ch < WET_M) & (cp == "beach"), "wetsand", cp)
	cp = np.where((ch < WET_M) & (cp == "meadow"), "rockweed", cp)
	# rows run far to near; heightfield_tris wants ascending y, so flip
	tris = heightfield_tris(f.x[0], f.y[::-1, 0], h[::-1], cp[::-1]) + rock_tris(f, h, force=force) + (rocks or [])
	return Mesh(tris=tris, lines=list(), yaw=np.pi / 2, roll=0.0, tone_steps=(0.45, 0.85), outline_step=0.6, waterline_parts={"granite", "beach", "meadow", "forest", "rockweed", "wetsand", "slab"})


# --- water ---------------------------------------------------------------

WATER = ["6cc6bb", "55b3b0", "469ca8", "3b869d", "357292", "2f6385"]
WATER_EDGES = [1.5, 4.0, 7.5, 12.0, 17.0]	# metres from the coast between bands
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16


def hexrgb(s: str) -> np.ndarray:
	return np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], float)


def sample(f: Field, a: np.ndarray, px: np.ndarray, py: np.ndarray) -> np.ndarray:
	'''Nearest-neighbour lookup of a fine-grid array at plane points.'''
	step = BLOCK_M / FINE
	i = np.clip(np.round((px - f.x[0, 0]) / step).astype(int), 0, a.shape[1] - 1)
	j = np.clip(np.round((f.y[0, 0] - py) / step).astype(int), 0, a.shape[0] - 1)
	return a[j, i]


def water_data(f: Field, h: np.ndarray, cam, light: np.ndarray, size: tuple[int, int], force: np.ndarray | None = None, beach: np.ndarray | None = None) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
	'''Per screen pixel of the water plane: what the water colour depends on.

	Args:
		f: The field.
		h: Land height on the field's grid.
		cam: The camera; the image's bottom-left pixel is plane (0, 0).
		light: Unit vector towards the light.
		size: Image (width, height) in pixels.
		force: Optional forced beach weight, as for vary_shore().
		beach: Optional beach weight per field point, instead of
			shore_kind()'s (for a field turned to another facing, whose
			noise must not be drawn again in the new frame).

	Returns:
		(metres out from the coast, island shadow, beach weight 0..1), each
		shape (height, width).
	'''
	W, H = size
	sx, sy = np.meshgrid(np.arange(W) + 0.5, np.arange(H) + 0.5)
	px = sx / cam.ppm
	py = (H - sy) / cam.ppm / np.sin(cam.elev)
	d = -sample(f, f.sd, px, py)
	# island shadows: march towards the light; shadowed if the land is higher
	# than the ray. Same light as the sprites, so shadows agree
	lx, ly = light[0], light[1]
	horiz = np.hypot(lx, ly)
	shade = np.zeros_like(d, bool)
	for t in np.arange(0.4, 8, 0.4):
		hh = sample(f, h, px + lx / horiz * t, py + ly / horiz * t)
		shade |= hh > t * light[2] / horiz
	wb = shore_kind(f)[0] if beach is None else beach
	wb = wb if force is None else np.maximum(wb, force)
	return d, shade, sample(f, wb, px, py)


def water(f: Field, h: np.ndarray, cam, light: np.ndarray) -> np.ndarray:
	'''RGB water for every screen pixel: dithered depth bands, surf, island
	shadows and glints. presentation/water.gdshader draws the same in game.'''
	W, H = VIEW
	sx, sy = np.meshgrid(np.arange(W) + 0.5, np.arange(H) + 0.5)
	px = sx / cam.ppm
	py = (H - sy) / cam.ppm / np.sin(cam.elev)
	d, shade, beach = water_data(f, h, cam, light, VIEW)
	# depth band with ordered dithering across each band edge
	edges = np.array(WATER_EDGES)
	jitter = (BAYER[(sy.astype(int)) % 4, (sx.astype(int)) % 4] - 0.5) * 0.8
	band = np.searchsorted(edges, d + jitter)
	rgb = np.array([hexrgb(c) for c in WATER])[band]
	# pale sandy shallows off beaches
	sand = (beach > 0.5) & (d + jitter * 1.5 < 2.6)
	rgb[sand] = rgb[sand] * 0.45 + hexrgb("9fdcc4") * 0.55
	n = value_noise(px * 3, py * 3, 6, 21)
	# surf: a bright line hugging the coast, and a broken second line offshore
	surf = (d < 0.45) | ((np.abs(d - 1.4) < 0.28) & (n > 0.45))
	rgb[surf] = hexrgb("d8f0e6")
	rgb[shade & ~surf] *= np.array([0.7, 0.76, 0.86])
	# glints: short bright dashes on open water
	g = (value_noise(px * 9, py * 18, 1.0, 31) > 0.86) & (d > 5) & ~shade
	rgb[g] = rgb[g] * 0.5 + hexrgb("bfe6ea") * 0.5
	# ripples: faint darker dashes, stretched across the screen
	rip = (value_noise(px * 6, py * 20, 1.0, 37) > 0.84) & (d > 3) & ~g
	rgb[rip] *= 0.9
	stamp_waves(rgb, d, shade)
	return rgb


# small hand-drawn wave marks: 1 lit crest, 2 shaded trough
WAVES = [
	["0110", "1001"],
	["01110", "10001", "02220"],
	["0110110", "1001001"],
	["011100", "100011", "022200"],
	["1", "2"],
]


def stamp_waves(rgb: np.ndarray, d: np.ndarray, shade: np.ndarray, seed: int = 13) -> None:
	'''Scatters small wave crests on open water, thicker where noise is high.

	Jittered-grid placement, so marks never touch; none near the coast.
	'''
	rng = np.random.default_rng(seed)
	H, W = d.shape
	cell = 26
	for cy in range(0, H, cell):
		for cx in range(0, W, cell):
			x, y = cx + int(rng.integers(0, cell - 8)), cy + int(rng.integers(0, cell - 4))
			if y + 3 >= H or x + 8 >= W or d[y, x] < 3.0 or shade[y, x]:
				continue
			if rng.random() > 0.25 + 0.5 * min(d[y, x] / 15, 1):
				continue
			for j, row in enumerate(WAVES[int(rng.integers(0, len(WAVES)))]):
				for i, c in enumerate(row):
					if c == "1":
						rgb[y + j, x + i] = rgb[y + j, x + i] * 0.4 + hexrgb("e2f4ee") * 0.6
					elif c == "2":
						rgb[y + j, x + i] *= 0.86


# --- land detail (screen space, on material and tone buffers) -------------


def detail(m: np.ndarray, t: np.ndarray, pal) -> np.ndarray:
	'''Hand-art touches pixgen's flat tones lack.

	- Grass and forest floor: broad lighter and darker patches.
	- Granite walls: vertical streaks.
	- A bright lip where grass meets the top of a wall below it.
	- Rockweed: the bottom 3 px of rock above the water turn weed-brown.
	'''
	H, W = m.shape
	sx, sy = np.meshgrid(np.arange(W), np.arange(H))
	g, rw = pal.ramp_index("granite"), pal.ramp_index("rockweed")
	soft = np.isin(m, [pal.ramp_index("meadow"), pal.ramp_index("forest")]) & (t > 0)
	patch = value_noise(sx * 1.0, sy * 1.6, 14, 41) + (BAYER[sy % 4, sx % 4] - 0.5) * 0.08
	t = np.where(soft & (patch > 0.64), np.minimum(t + 1, 3), np.where(soft & (patch < 0.34), np.maximum(t - 1, 1), t))
	rock = (m == g) & (t > 0)
	streak = value_noise(sx * 1.0, sy * 0.08, 2.5, 43)
	t = np.where(rock & (streak > 0.68), np.minimum(t + 1, 3), np.where(rock & (streak < 0.3), np.maximum(t - 1, 1), t))
	below = np.vstack([m[1:], np.full((1, W), -1)])
	t = np.where(soft & (below == g), 3, t)
	water_below = np.zeros_like(m, bool)
	for k in (1, 2, 3):
		water_below |= np.vstack([m[k:], np.full((k, W), -1)]) == -1
	m[rock & water_below] = rw
	return t


TUFTS = 0.012	# share of grass pixels that get a tuft
SPECKLE = 0.035	# share of rock and sand pixels a shade lighter or darker


def texture(m: np.ndarray, t: np.ndarray, pal, seed: int = 47) -> np.ndarray:
	'''Small pixel texture on top of detail() (context section 39, I), lit
	like the meshes (from the front left and above), in each ramp's own
	shades.

	- Grass (meadow, forest floor): tufts, a lit blade over its shadow.
	- Granite and slab: speckle, and short horizontal joints (a dark crack
	  with a lit lip above it) across the vertical streaks.
	- Sand: a faint speckle of grains.

	Returns:
		The tones.
	'''
	H, W = m.shape
	t = t.copy()
	rng = np.random.default_rng(seed)
	r = rng.random((H, W))
	sx, sy = np.meshgrid(np.arange(W), np.arange(H))
	on = (m >= 0) & (t > 0)
	below, right = _shift(m, -1, 0, -1), _shift(m, 0, -1, -1)
	soft = on & np.isin(m, [pal.ramp_index("meadow"), pal.ramp_index("forest")])
	# a tuft is a small lit "v" (its foot and two blades above either side)
	# over a shadow pixel
	tuft = soft & (r < TUFTS) & (below == m) & (right == m) & (_shift(m, 0, 1, -1) == m) & (_shift(t, -1, 0, 0) > 0)
	blades = tuft | ((_shift(tuft, -1, 1, False) | _shift(tuft, -1, -1, False)) & soft)
	t[blades] = np.minimum(t[blades] + 1, 3)
	shadow = _shift(tuft, 1, 0, False) & soft
	t[shadow] = np.maximum(t[shadow] - 1, 1)
	rock = on & np.isin(m, [pal.ramp_index("granite"), pal.ramp_index("slab")])
	sand = on & np.isin(m, [pal.ramp_index("beach"), pal.ramp_index("wetsand")])
	grain = (rock & (r > 1 - SPECKLE)) | (sand & (r > 1 - SPECKLE / 2))
	t[grain] = np.where(r[grain] > 1 - SPECKLE / 4, np.minimum(t[grain] + 1, 3), np.maximum(t[grain] - 1, 1))
	# joints: rows a few px apart (jittered per column band), in short dashes
	band = (value_noise(sx * 1.0, sy * 0.0, 9, 53) * 7).astype(int)
	dash = value_noise(sx * 1.0, sy * 1.0, 4, 59) > 0.62
	crack = rock & ((sy + band) % 7 == 0) & dash & (below == m)
	t[crack] = 1
	lip = _shift(crack, -1, 0, False) & rock & ~crack	# the pixel above a crack
	t[lip] = np.minimum(t[lip] + 1, 3)
	return t


CREASE_TOP, CREASE_FACE = 0.8, 0.55	# normal z of a level top and of a steep face
RIDGE_M = 1.0	# depth jump within one material that draws an outline


def edges(m: np.ndarray, t: np.ndarray, d: np.ndarray, nrm: np.ndarray) -> np.ndarray:
	'''Outlines pixgen's depth test leaves out on land (context section 39,
	I), in each material's outline tone (tone 0).

	- The top edge of every wall, riser and coastal bank: the first pixel
	  of a steep face under a level top (pixgen sees no depth jump there).
	- A ridge in front of more of the same ground: a depth jump of RIDGE_M
	  within one material (pixgen outlines only where materials change).
	- None along the waterline, which the surf already draws.

	Args:
		m: Materials, after detail().
		t: Tones, after detail().
		d: Depths (bigger is nearer).
		nrm: Unit normals per pixel, zero where none.

	Returns:
		The tones.
	'''
	t = t.copy()
	nz = nrm[..., 2]
	top = _shift(np.where(m >= 0, nz, 0.0), 1, 0, 0.0)	# the pixel above
	t[(m >= 0) & (top > CREASE_TOP) & (nz > 0) & (nz < CREASE_FACE)] = 0
	for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
		n, nd = _shift(m, dy, dx, -1), _shift(d, dy, dx, -1e9)
		t[(m >= 0) & (n == m) & (nd - d > RIDGE_M)] = 0
	t[(m >= 0) & (t == 0) & (_shift(m, -1, 0, -1) < 0)] = 1	# nothing below: the waterline
	return t


# --- compositing ---------------------------------------------------------


def load_model(asset: str):
	'''An art/ model's module (its geometry() and any constants).'''
	if str(ART) not in sys.path:
		sys.path.insert(0, str(ART))	# models share code kept in art/, as in pixgen.build
	spec = importlib.util.spec_from_file_location(asset.replace("/", "_"), ART / asset / "model.py")
	mod = importlib.util.module_from_spec(spec)
	spec.loader.exec_module(mod)
	return mod


def model_mesh(asset: str, params: dict, scale: float = 1.0) -> Mesh:
	'''One frame of an art/ model's mesh, optionally scaled about its origin.'''
	mesh = load_model(asset).geometry(params)
	if scale != 1.0:
		mesh = replace(mesh, tris=[(*(tuple(np.multiply(v, scale)) for v in t[:3]), t[3]) for t in mesh.tris])
	return mesh


def model_sprite(asset: str, params: dict, palette: str, cam, canvas: tuple[int, int], pivot: tuple[int, int], scale: float = 1.0) -> np.ndarray:
	'''Renders one frame of an art/ model with this camera (and its light),
	optionally scaled about its origin.'''
	img = render_mesh(model_mesh(asset, params, scale), cam, load_palette(ART / "palettes" / f"{palette}.json"), canvas, pivot)
	return np.array(img.convert("RGBA"))


def tree_sprites(cam) -> dict[str, list[np.ndarray]]:
	'''Every size and shade of every species, as RGBA sprites.'''
	out = dict()
	for kind, (asset, palette, scales) in TREES.items():
		out[kind] = list()
		for sc in scales:
			spr = model_sprite(asset, dict(), palette, cam, TREE_CANVAS, TREE_PIVOT, sc)
			for k in TREE_SHADES:
				v = spr.copy()
				v[..., :3] = np.clip(v[..., :3] * k, 0, 255)
				out[kind].append(v)
	return out


def pick_tree(f: Field, h: np.ndarray, parts: np.ndarray, j: int, i: int, rng: np.random.Generator) -> str | None:
	'''Which species grows at a fine-grid point, if any.

	- Forest: clumps where the broad noise is high, none near the shore.
	  Mostly spruce with fir mixed in, an odd white pine above them, and
	  birch on the thin edges of each clump.
	- Pitch pine: scattered alone on open ground near the coast.
	'''
	sd = f.sd[j, i]
	if parts[j, i] == "forest" and sd > 2.0:
		w = smooth((f.n1[j, i] - 0.45) / 0.2)
		if rng.random() >= 0.9 * w:
			return None
		if w < 0.4 and rng.random() < 0.3:
			return "birch"
		r = rng.random()
		return "white_pine" if r < 0.02 else "fir" if r < 0.36 else "spruce"
	if parts[j, i] in ("meadow", "slab") and 0.6 < sd < 3.5 and h[j, i] > 0.6 and rng.random() < 0.015:
		return "pitch_pine"
	return None


def paste(img: np.ndarray, dep: np.ndarray, spr: np.ndarray, at: tuple[int, int], pivot: tuple[int, int], depth: float, alpha: np.ndarray | None = None) -> None:
	'''Draws a sprite with its pivot at `at`, hidden behind nearer terrain.

	With `alpha`, the sprite is baked in: drawn pixels become opaque and take
	the sprite's depth, so later sprites and the game sort against it.
	'''
	x0, y0 = at[0] - pivot[0], at[1] - pivot[1]
	h, w = spr.shape[:2]
	for j in range(h):
		for i in range(w):
			x, y = x0 + i, y0 + j
			if 0 <= x < img.shape[1] and 0 <= y < img.shape[0] and spr[j, i, 3] > 0 and dep[y, x] <= depth + 0.3:
				img[y, x] = spr[j, i, :3]
				if alpha is not None:
					alpha[y, x] = 255
					dep[y, x] = max(dep[y, x], depth)


def render(variant: str, board: dict) -> Image.Image:
	name, light, palette_name = VARIANTS[variant]
	cam = replace(load_cameras(ART / "art.json")["board"], light=LIGHTS[light])
	pal = load_palette(ART / "palettes" / f"{palette_name}.json")
	x0 = CENTRE[0] - 15
	y1 = CENTRE[1] + 29.4 / 2
	f = build_field(board, x0, y1)
	h, parts = vary_shore(f, *SHAPES[name](f))
	m, t, dep, _ = mesh_buffers(land_mesh(f, h, parts), cam, pal, VIEW, (0, VIEW[1]))
	t = detail(m, t, pal)
	land = np.array(colour(m, t, pal.lut))
	img = water(f, h, cam, cam.light_dir).astype(np.uint8)
	on = land[..., 3] > 0
	img[on] = land[on, :3]
	dep = np.where(on, dep, -1e9)
	# the game grid: small crosses at block corners on open water
	for by in range(int(y1 - 31), int(y1) + 2):
		for bx in range(x0, x0 + 31):
			sx = round((bx - x0) * BLOCK_M * cam.ppm)
			sy = round(VIEW[1] - (y1 - by) * BLOCK_M * np.sin(cam.elev) * cam.ppm)
			if 1 <= sx < VIEW[0] - 1 and 1 <= sy < VIEW[1] - 1 and not on[sy, sx]:
				for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
					img[sy + dy, sx + dx] = img[sy + dy, sx + dx] * 0.75 + 255 * 0.25
	# trees: five species, far to near
	sprites = tree_sprites(cam)
	rng = np.random.default_rng(5)
	spots = list()
	for j in range(0, h.shape[0], 2):
		for i in range(0, h.shape[1], 2):
			kind = pick_tree(f, h, parts, j, i, rng)
			if kind:
				p = np.array([f.x[j, i] + rng.uniform(-0.4, 0.4), f.y[j, i] + rng.uniform(-0.4, 0.4), h[j, i]])
				spots.append((p, kind))
	spots.sort(key=lambda s: -s[0][1])
	for p, kind in spots:
		x, up, d = cam.project(p)
		options = sprites[kind]
		paste(img, dep, options[int(rng.integers(0, len(options)))], (round(x * cam.ppm), round(VIEW[1] - up * cam.ppm)), TREE_PIVOT, d)
	# a few dinghies on open water for scale
	boat = model_sprite("boat/mudskipper", {"heading": 45.0, "wind": 45.0}, "mudskipper", cam, (64, 64), (32, 46))
	for b in board["start_blocks"][::3][:4]:
		p = np.array([(b[0] - x0 + 0.5) * BLOCK_M, (y1 - b[1] - 0.5) * BLOCK_M, 0.0])
		x, up, d = cam.project(p)
		paste(img, dep, boat, (round(x * cam.ppm), round(VIEW[1] - up * cam.ppm)), (32, 46), d)
	return Image.fromarray(img)


if __name__ == "__main__":
	board = json.loads((HERE / "board_seed1.json").read_text())
	names = sys.argv[1:] or list(VARIANTS)
	out = HERE / "out"
	out.mkdir(exist_ok=True)
	shots = list()
	for name in names:
		img = render(name, board)
		img.save(out / f"{name}.png")
		shots.append((name, img))
		print("wrote", out / f"{name}.png")
	sheet = Image.new("RGB", (VIEW[0] * 2, VIEW[1] * ((len(shots) + 1) // 2)), "black")
	for k, (name, img) in enumerate(shots):
		sheet.paste(img, ((k % 2) * VIEW[0], (k // 2) * VIEW[1]))
		ImageDraw.Draw(sheet).text(((k % 2) * VIEW[0] + 6, (k // 2) * VIEW[1] + 4), name, fill="white")
	sheet.save(out / "sheet.png")
