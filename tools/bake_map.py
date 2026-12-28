'''Bakes preset maps: the chosen island look rendered offline for a map config.

The game regenerates the board from the config (core/map_gen.gd is
deterministic) and draws these layers on it; map.json keeps the land so the
game can check the two agree.

Writes maps/<name>/ for configs/maps/<name>.json, for the view from the south
(facing N, north up the screen); the views facing E, S and W (context section
39, J: the camera swings to four facings) add "_e", "_s", "_w" to the names
of land, depth, tree_depth, water and cove_rocks:
	land.png	land and rocks, RGBA; alpha marks land
	depth.png	per land pixel, the board row a boat must be south of to be
		drawn in front of it: (row + margin) * 1000 as R * 256 + G
	tree_depth.png	the same with the trees in (for x-raying what they hide)
	trees.png	every tree sprite (species, size and shade) in a grid of
		cells; the trees themselves are drawn by the game as sprites
		(context section 39, I), listed in map.json
	water.png	per pixel of the water plane: R metres out from the coast
		* 10, G island shadow, B beach weight
	map.json	seed, sizes, camera, the board's land, the lighthouses
		(style, lamp and foot in world px, for the night light), the
		coves (blocks, and the cell and pivot of cove_rocks.png) and the
		trees (per tree its foot in world px, its cell in trees.png and
		the row it sorts at; with the cell size, pivot and columns)
	cove_rocks.png	per cove, a pile of shore rocks the game shows where
		the voyage leaves the cove empty (only for maps with coves)
	map_config.json	a copy of the config it was baked from

Every facing renders the same world (heights, rocks, tree spots, lighthouse
sites, cove piles), built once in the N frame and turned; map.json keeps N's
trees and lighthouses at the top level and the other facings' in "views".

Every map in configs/maps/ gets the current look automatically (context
section 28): with no names, bakes each map whose bake is missing or stale.
Stale means its config, the bake code or the art changed since (a hash of
those inputs is kept in map.json as "inputs"), or the generator now gives
different land.

Usage, from the repo root:
	uv run python tools/bake_map.py	(bake every missing or stale map)
	uv run python tools/bake_map.py standard_1 [name ...]	(bake these)
	uv run python tools/bake_map.py --check	(list stale maps; exit 1 if any)
'''
from dataclasses import dataclass, replace
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys

import numpy as np
from PIL import Image

from pixgen.camera import load_cameras
from pixgen.finish import colour
from pixgen.palette import load_palette
from pixgen.finish import _shift
from pixgen.raster_mesh import mesh_buffers

ROOT = Path(__file__).resolve().parent.parent
# ponytail: reuses the style lab's functions directly; move them into their
# own module when the lab is retired or a second look appears
sys.path.insert(0, str(ROOT / "art" / "_style_lab"))
import lab	# noqa: E402 - needs the sys.path entry above

MARGIN = 3	# blocks of open sea drawn round the board; tall land fits in it
BLOCK_PX = (32, 18)	# must match presentation's BLOCK
LIGHT = "front"
PALETTE = "terrain-painterly"
# lighthouses (context section 39, G and I): how many, how far apart, their
# size against the life-size model, and how much clear grass they stand on
LIGHTHOUSES = 2
LIGHTHOUSE_APART_M = 60.0
LIGHTHOUSE_SCALE = 0.8
LIGHTHOUSE_CLEAR_M = 3.0	# no trees this close to the tower
# shore rocks (context section 39, H): natural beaches this many blocks from
# every cove get small boulders, so only campsites read as landing spots;
# each cove gets its own little rock pile in cove_rocks.png, which the game
# shows over the coves its voyage leaves empty
COVE_CLEAR = 2.0
BEACH_ROCKS = 0.2	# chance per field point on the waterline of open beach
COVE_ROCKS = 10	# boulders per cove, at most
COVE_CELL = (96, 80)	# px of one cove's sprite in cove_rocks.png
COVE_PIVOT = (48, 44)	# where the cove block's centre falls in it
TREE_COLUMNS = 8	# cells per row of trees.png
FACINGS = ("", "_e", "_s", "_w")	# file suffix per facing, N first (today's names)


def board_to_view(k: int, w: int, h: int, p: np.ndarray) -> np.ndarray:
	'''Board corner coordinates (block b spans b..b+1) of a board w x h to
	the same point as seen facing k (0..3 = N, E, S, W at the top of the
	screen); presentation/facing.gd does the same for block centres.'''
	x, y = p[..., 0], p[..., 1]
	return np.stack([(x, y), (y, w - x), (w - x, h - y), (h - y, x)][k], axis=-1)


@dataclass(frozen=True)
class View:
	'''The board as seen from one facing (context section 39, J). The N
	frame's plane is turned k quarter turns anticlockwise about its origin
	(so the facing's compass direction points away from the camera), then
	shifted so the turned board again sits MARGIN blocks in from the image's
	bottom-left corner. The camera and its light stay put: every facing is
	lit from the front left, as the palettes were tuned.'''
	k: int
	w: int	# the board's width and height as seen (E and W swap them)
	h: int
	shift: tuple[float, float]	# plane metres added after turning

	@staticmethod
	def make(k: int, w: int, h: int) -> "View":
		vw, vh = (w, h) if k % 2 == 0 else (h, w)
		corner = board_to_view(k, w, h, np.array([-MARGIN, h + MARGIN], float))	# the N plane's origin
		v = View(k, vw, vh, ((corner[0] + MARGIN) * lab.BLOCK_M, (vh + MARGIN - corner[1]) * lab.BLOCK_M))
		g = np.array([2.3, 5.7])	# a board point: turned from the N plane, it lands where the view puts it
		n = np.array([(g[0] + MARGIN) * lab.BLOCK_M, (h + MARGIN - g[1]) * lab.BLOCK_M])
		u = board_to_view(k, w, h, g)
		assert np.allclose(v.turn(n), [(u[0] + MARGIN) * lab.BLOCK_M, (vh + MARGIN - u[1]) * lab.BLOCK_M]), "facing turn and board_to_view disagree"
		return v

	@property
	def suffix(self) -> str:
		return FACINGS[self.k]

	@property
	def yaw(self) -> float:
		'''Added to a mesh's yaw to turn it with the plane.'''
		return -self.k * np.pi / 2

	@property
	def size(self) -> tuple[int, int]:
		'''The images' (width, height) in px.'''
		return ((self.w + 2 * MARGIN) * BLOCK_PX[0], (self.h + 2 * MARGIN) * BLOCK_PX[1])

	def turn(self, p: np.ndarray) -> np.ndarray:
		'''N-frame plane points (..., 2 or 3; z kept) in this view's plane.'''
		p = np.asarray(p, float)
		x, y = p[..., 0], p[..., 1]
		x, y = [(x, y), (-y, x), (-x, -y), (y, -x)][self.k]
		return np.concatenate([np.stack([x + self.shift[0], y + self.shift[1]], axis=-1), p[..., 2:]], axis=-1)

	def render(self, mesh, cam, pal) -> tuple[np.ndarray, np.ndarray, np.ndarray, np.ndarray]:
		'''mesh_buffers for an N-frame mesh with its origin at the N plane's
		origin, turned into this view; depths are this view's.'''
		size = self.size
		pivot = (self.shift[0] * cam.ppm, size[1] - self.shift[1] * np.sin(cam.elev) * cam.ppm) if self.k else (0, size[1])
		m, t, d, nrm = mesh_buffers(replace(mesh, yaw=mesh.yaw + self.yaw), cam, pal, size, pivot)
		return m, t, np.where(m >= 0, d - self.shift[1] * np.cos(cam.elev), d), nrm

	def field(self, f: "lab.Field", *arrays: np.ndarray | None) -> tuple["lab.Field", list]:
		'''The N field and arrays on its grid, turned into this view: the
		same values (nothing is re-noised), on a grid whose rows again run
		far to near and columns left to right.'''
		def rot(a: np.ndarray | None) -> np.ndarray | None:
			return None if a is None else np.ascontiguousarray(np.rot90(a, self.k))
		xy = self.turn(np.stack([f.x, f.y], axis=-1))
		g = lab.Field(rot(xy[..., 0]), rot(xy[..., 1]), rot(f.sd), rot(f.n1), rot(f.n2))
		assert g.x[0, 1] > g.x[0, 0] and g.y[1, 0] < g.y[0, 0], "turned field's grid runs the wrong way"
		return g, [rot(a) for a in arrays]


def beach_weight(f: "lab.Field", sand: list[list[int]], x0: float, y1: float) -> np.ndarray | None:
	'''Weight 0..1 of the forced start beach per field point (context section
	33): the box round the sand blocks, a block wider each way, soft at its
	edges. None if the map has no beach.'''
	if not sand:
		return None
	b = np.array(sand)
	gx, gy = f.x / lab.BLOCK_M + x0, y1 - f.y / lab.BLOCK_M	# board coordinates, block edges at whole numbers
	lo, hi = b.min(axis=0) - 1, b.max(axis=0) + 2
	inside = np.minimum(np.minimum(gx - lo[0], hi[0] - gx), np.minimum(gy - lo[1], hi[1] - gy))
	return lab.smooth(inside * lab.BLOCK_M / 1.5)


def beach_blocks(f: "lab.Field", parts: np.ndarray, x0: float, y1: float, w: int, h: int) -> list[int]:
	'''Per board block, row by row, 1 if the baked art drew its coast as
	beach (context section 33, item 3): at least half the field points on its
	coastal fringe (the first 2 m of land) are beach. The game reads this to
	choose how a boat camps there, so the art and the game agree.'''
	gx, gy = np.floor(f.x / lab.BLOCK_M + x0).astype(int), np.floor(y1 - f.y / lab.BLOCK_M).astype(int)
	fringe = (f.sd >= 0) & (f.sd < 2.0) & (gx >= 0) & (gx < w) & (gy >= 0) & (gy < h)
	idx = gy[fringe] * w + gx[fringe]
	total = np.bincount(idx, minlength=w * h)
	sand = np.bincount(idx, weights=(parts[fringe] == "beach").astype(float), minlength=w * h)
	return [int(t > 0 and s * 2 >= t) for s, t in zip(sand, total)]


def window_range(a: np.ndarray, up: int, down: int, left: int, right: int) -> tuple[np.ndarray, np.ndarray]:
	'''Per field point (j, i), the min and max of a over rows j - up to
	j + down and columns i - left to i + right (edges clamped).'''
	p = np.pad(a, ((up, down), (left, right)), mode="edge")
	win = np.lib.stride_tricks.sliding_window_view(p, (up + down + 1, left + right + 1))
	return win.min(axis=(2, 3)), win.max(axis=(2, 3))


def lighthouse_sites(f: "lab.Field", hgt: np.ndarray, parts: np.ndarray, w: int, h: int, x0: float, y1: float) -> list[tuple[int, int, float]]:
	'''Field points (row, column) for the lighthouses, best first, with the
	height of the ground they stand at.

	A site is grass on top of the land, never a cliff face: meadow or forest
	(the trees are cleared round it) 2.5 to 6 m back from the coast, at least
	1 m up, level under the tower (heights within 0.6 m over about 1.2 m
	each way; it stands at the lowest, so nothing floats), and with the
	ground behind it to the north-west, where the house goes, no lower
	(within 0.25 m) and not much higher (it sinks into a rise up to 1.2 m).
	Among those, the most open to the sea (the share of water within about
	10 m) wins: points and headlands, as on the Maine coast, with a little
	extra for height. Open meadow is worth a little more than forest.
	Sites stand on the board, 4 blocks in from the edge (which fades out),
	and at least LIGHTHOUSE_APART_M apart.
	'''
	step = lab.BLOCK_M / lab.FINE
	k = int(round(1.2 / step))
	lo, hi = window_range(hgt, k, k, k, k)
	house_lo, house_hi = window_range(hgt, int(round(2.0 / step)), 0, int(round(3.2 / step)), 0)	# rows run north to south
	sea = lab.blur((f.sd < 0).astype(float), 10.0 / step / 2)
	gx, gy = f.x / lab.BLOCK_M + x0, y1 - f.y / lab.BLOCK_M
	ok = np.isin(parts, ["meadow", "forest"]) & (f.sd > 2.5) & (f.sd < 6.0) & (hgt > 1.0) & (hi - lo < 0.6)
	ok &= (house_lo >= lo - 0.25) & (house_hi <= lo + 1.2)
	ok &= (gx >= 4) & (gx < w - 4) & (gy >= 4) & (gy < h - 4)	# clear of the faded map border
	score = np.where(ok, sea + 0.02 * hgt + 0.1 * (parts == "meadow"), -1.0)	# open meadow before forest
	order = np.lexsort((np.arange(score.size), -score.ravel()))
	sites = list()
	for idx in order:
		if score.flat[idx] < 0 or len(sites) == LIGHTHOUSES:
			break
		j, i = divmod(int(idx), score.shape[1])
		if all(np.hypot(f.x[j, i] - f.x[a, b], f.y[j, i] - f.y[a, b]) > LIGHTHOUSE_APART_M for a, b, _ in sites):
			sites.append((j, i, float(lo[j, i])))
	return sites


def cleared(dx: float, dy: float) -> bool:
	'''True if a tree this far (plane metres) from a lighthouse's foot is
	cleared: within LIGHTHOUSE_CLEAR_M, or in front of it (nearer the
	viewer, so it would hide the tower) within twice that.'''
	return np.hypot(dx, dy) < LIGHTHOUSE_CLEAR_M or (abs(dx) < LIGHTHOUSE_CLEAR_M and -2 * LIGHTHOUSE_CLEAR_M < dy < 0)


def in_front(m: np.ndarray, d: np.ndarray, d0: float, dep: np.ndarray, ax: int, ay: int) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
	'''The pixels of a rendered model (mesh_buffers' material m and depth d,
	its origin at depth d0) placed with its top-left at land pixel (ax, ay)
	that are nearer the camera than the terrain there (depth dep): the
	model's rows, columns and true depths. Outline pixels grown past the
	silhouette take their neighbour's depth.'''
	for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
		d = np.where((m >= 0) & (d < -1e8), np.maximum(d, _shift(d, dy, dx, -1e9)), d)
	jj, ii = np.nonzero(m >= 0)
	yy, xx = ay + jj, ax + ii
	on = (yy >= 0) & (yy < dep.shape[0]) & (xx >= 0) & (xx < dep.shape[1])
	jj, ii, yy, xx = jj[on], ii[on], yy[on], xx[on]
	dd = d[jj, ii] + d0
	near = dd >= dep[yy, xx] - 0.05
	return jj[near], ii[near], dd[near]


def bake_lighthouses(rgb: np.ndarray, dep: np.ndarray, alpha: np.ndarray, sites: list[tuple[int, int, float]], f: "lab.Field", cam, view: View, w: int, h: int, seed: int) -> list[dict]:
	'''Renders the lighthouses into the land, in 3D: each pixel of the
	model is drawn only where it is nearer the camera than the terrain
	there, so the footing sinks into the grass and a rise in front hides
	the foot. Drawn pixels become land with the model's depth, so trees
	and the game's boats sort against them.

	Args:
		sites: From lighthouse_sites() on the N field f (w x h the N
			board's size); drawn into the view's images.

	Returns:
		Per lighthouse: style 0..4, and the lamp and the tower's foot in
		world px (block b's corner at b * BLOCK_PX), and the foot in the
		view's plane.
	'''
	pal = load_palette(ROOT / "art" / "palettes" / "lighthouse-painterly.json")
	styles = np.random.default_rng([seed, w, h]).permutation(5)	# different styles on one map, and maps of one seed differ
	lamp_z = lab.load_model("lighthouses").LAMP_Z
	ce, se = np.cos(cam.elev), np.sin(cam.elev)
	canvas, pivot = (120, 120), (70, 100)
	out = list()
	for n, (j, i, ground) in enumerate(sites):
		style = int(styles[n])
		p = view.turn(np.array([f.x[j, i], f.y[j, i], ground]))
		mesh = lab.model_mesh("lighthouses", {"style": style}, LIGHTHOUSE_SCALE)
		m, t, d, _ = mesh_buffers(replace(mesh, yaw=mesh.yaw + view.yaw), cam, pal, canvas, pivot)
		img = np.array(colour(m, t, pal.lut))
		x, up, d0 = cam.project(p)
		ax, ay = int(round(x * cam.ppm)) - pivot[0], int(round(rgb.shape[0] - up * cam.ppm)) - pivot[1]
		jj, ii, dd = in_front(m, d, d0, dep, ax, ay)
		yy, xx = ay + jj, ax + ii
		rgb[yy, xx] = img[jj, ii, :3]
		alpha[yy, xx] = 255
		# the depth map wants ground depth (as for trees, which take their
		# foot's): each pixel's plane y from its screen height and true
		# depth, at the foot's height
		yw = (rgb.shape[0] - yy) / cam.ppm * se - dd * ce
		dep[yy, xx] = -yw * ce + ground * se
		lamp = p + np.array([0.0, 0.0, lamp_z[style] * LIGHTHOUSE_SCALE])
		lx, lup, _ = cam.project(lamp)
		off = np.array(BLOCK_PX) * MARGIN
		out.append({"style": style, "lamp": [round(lx * cam.ppm - off[0], 1), round(rgb.shape[0] - lup * cam.ppm - off[1], 1)], "foot": [round(x * cam.ppm - off[0], 1), round(rgb.shape[0] - up * cam.ppm - off[1], 1)], "plane": [float(p[0]), float(p[1])]})
	return out


def board_xy(f: "lab.Field", x0: float, y1: float) -> tuple[np.ndarray, np.ndarray]:
	'''Per field point, its board coordinates (block b spans b..b+1).'''
	return f.x / lab.BLOCK_M + x0, y1 - f.y / lab.BLOCK_M


def beach_rocks(f: "lab.Field", hgt: np.ndarray, coves: list[list[int]], force: np.ndarray | None, x0: float, y1: float, seed: int) -> list[tuple]:
	'''Small boulders strewn along the waterline of natural beaches more
	than COVE_CLEAR blocks from every cove (context section 39, H), so on a
	map with coves only a cove reads as a place to land. None on the forced
	start beach; none on maps without coves (their campsites can be any
	shore block). Its own random stream: the other rocks stay put.'''
	if not coves:
		return []
	wb, _ = lab.shore_kind(f)
	gx, gy = board_xy(f, x0, y1)
	near = np.full(f.x.shape, np.inf)
	for cx, cy in coves:
		near = np.minimum(near, np.hypot(gx - cx - 0.5, gy - cy - 0.5))
	weight = wb * lab.smooth(near - COVE_CLEAR) * (1.0 if force is None else 1.0 - force)
	rng = np.random.default_rng([seed, 39])
	tris = list()
	for j, i in np.argwhere((f.sd > -1.6) & (f.sd < 0.4) & (hgt < 0.5) & (weight > 0.05)):
		if rng.random() < BEACH_ROCKS * weight[j, i]:
			tris += lab.boulder(rng, f.x[j, i] + rng.uniform(-0.2, 0.2), f.y[j, i] + rng.uniform(-0.2, 0.2), rng.uniform(0.3, 0.6), hgt[j, i])
	return tris


def cove_piles(f: "lab.Field", hgt: np.ndarray, coves: list[list[int]], x0: float, y1: float, seed: int) -> list[tuple[int, np.ndarray, list]]:
	'''A little pile of boulders along each cove's shore (context section
	39, H), in the N frame. The game shows a cove's pile when its voyage
	leaves the cove empty, so the notch reads as rocky, not a campsite; the
	bake can't know which coves those are, since the voyage picks campsites.

	Returns:
		Per cove with rocks: its index, its block's centre in plane metres
		and the boulders' triangles about that centre.
	'''
	gx, gy = board_xy(f, x0, y1)
	piles = list()
	for k, (cx, cy) in enumerate(coves):
		rng = np.random.default_rng([seed, 30, k])
		spots = np.argwhere((gx > cx - 0.1) & (gx < cx + 1.1) & (gy > cy - 0.1) & (gy < cy + 1.1) & (f.sd > -1.6) & (f.sd < 0.5) & (hgt < 0.5))
		rng.shuffle(spots)
		centre = np.array([(cx + 0.5 - x0) * lab.BLOCK_M, (y1 - cy - 0.5) * lab.BLOCK_M, 0.0])	# plane metres
		picked, tris = list(), list()
		for j, i in spots:
			if len(picked) == COVE_ROCKS:
				break
			if all(np.hypot(f.x[j, i] - a, f.y[j, i] - b) > 0.7 for a, b in picked):
				picked.append((f.x[j, i], f.y[j, i]))
				tris += lab.boulder(rng, f.x[j, i] - centre[0] + rng.uniform(-0.15, 0.15), f.y[j, i] - centre[1] + rng.uniform(-0.15, 0.15), rng.uniform(0.3, 0.6), hgt[j, i])
		if tris:
			piles.append((k, centre, tris))
	return piles


def cove_rocks(piles: list[tuple[int, np.ndarray, list]], count: int, dep: np.ndarray, cam, view: View) -> np.ndarray | None:
	'''cove_piles() rendered as in the land for one view and drawn only
	where nearer the camera than the terrain (dep, the land's depth with
	trees).

	Returns:
		cove_rocks.png's pixels, RGBA: cove k's sprite in the k-th
		COVE_CELL along one row (count coves), its cove block's centre at
		COVE_PIVOT; None without coves.
	'''
	if not count:
		return None
	pal = load_palette(ROOT / "art" / "palettes" / f"{PALETTE}.json")
	sheet = np.zeros((COVE_CELL[1], COVE_CELL[0] * count, 4), np.uint8)
	for k, centre, tris in piles:
		mesh = lab.Mesh(tris=tris, lines=list(), yaw=np.pi / 2 + view.yaw, roll=0.0, tone_steps=(0.45, 0.85), outline_step=0.6, waterline_parts={"granite"})
		m, t, d, _ = mesh_buffers(mesh, cam, pal, COVE_CELL, COVE_PIVOT)
		img = np.array(colour(m, t, pal.lut))
		x, up, d0 = cam.project(view.turn(centre))
		ax, ay = int(round(x * cam.ppm)) - COVE_PIVOT[0], int(round(dep.shape[0] - up * cam.ppm)) - COVE_PIVOT[1]
		jj, ii, _ = in_front(m, d, d0, dep, ax, ay)
		sheet[jj, k * COVE_CELL[0] + ii] = img[jj, ii]
	return sheet


def tree_atlas(sprites: dict[str, list[np.ndarray]]) -> tuple[np.ndarray, dict[str, int], tuple[int, int], tuple[int, int]]:
	'''Every tree sprite in one image for the game (context section 39, I),
	cropped to the box all of them fit in, TREE_COLUMNS cells a row.

	Returns:
		(the image RGBA, each species' first cell, the cell size and the
		pivot, where a tree's foot falls in its cell)
	'''
	flat = [s for kind in sprites for s in sprites[kind]]
	used = np.any(np.stack([s[..., 3] > 0 for s in flat]), axis=0)
	rows, cols = np.nonzero(np.any(used, axis=1))[0], np.nonzero(np.any(used, axis=0))[0]
	top, bottom, left, right = rows[0], rows[-1] + 1, cols[0], cols[-1] + 1
	cw, ch = int(right - left), int(bottom - top)
	sheet = np.zeros((ch * -(-len(flat) // TREE_COLUMNS), cw * TREE_COLUMNS, 4), np.uint8)
	for k, s in enumerate(flat):
		r, c = divmod(k, TREE_COLUMNS)
		sheet[r * ch:(r + 1) * ch, c * cw:(c + 1) * cw] = s[top:bottom, left:right]
	first, n = dict(), 0
	for kind in sprites:
		first[kind], n = n, n + len(sprites[kind])
	return sheet, first, (cw, ch), (int(lab.TREE_PIVOT[0] - left), int(lab.TREE_PIVOT[1] - top))


def depth_rows(dep: np.ndarray, cam, y1: float) -> np.ndarray:
	'''Camera depths as the ground row with the same depth (depth = -y cos e
	for ground points), in board corner rows (block b spans rows b..b+1).'''
	return y1 - (-dep / np.cos(cam.elev)) / lab.BLOCK_M


def save_depth(path: Path, row: np.ndarray, alpha: np.ndarray) -> None:
	'''Writes a depth image: (row + MARGIN) * 1000 as R * 256 + G where alpha
	is set, 0 elsewhere.'''
	v = np.where(alpha > 0, np.clip(np.round((row + MARGIN) * 1000), 0, 65535), 0).astype(np.uint32)
	Image.fromarray(np.dstack([v >> 8, v & 255, np.zeros_like(v)]).astype(np.uint8), "RGB").save(path)


def input_files(name: str) -> list[Path]:
	'''Every file a map's bake depends on, besides the land itself.'''
	art = [p for p in (ROOT / "art").rglob("*") if p.is_file() and not p.name.startswith(".") and not {"__pycache__", "out", "boat"} & set(p.relative_to(ROOT / "art").parts)]
	pixgen = [p for p in (ROOT.parent.parent / "pixgen").rglob("*.py") if ".venv" not in p.parts and "tests" not in p.parts]
	files = [ROOT / "configs" / "maps" / f"{name}.json", Path(__file__).resolve(), ROOT / "tools" / "dump_board.gd"]
	return files + sorted(art) + sorted(pixgen)


def input_hash(name: str) -> str:
	'''A hash of every input file's path and bytes. Paths are taken from the
	project (or pixgen) folder, so renaming or moving the folder keeps bakes
	current.'''
	h = hashlib.sha256()
	pixgen = ROOT.parent.parent / "pixgen"
	for p in input_files(name):
		h.update(str(p.relative_to(ROOT if p.is_relative_to(ROOT) else pixgen)).encode())
		h.update(p.read_bytes())
	return h.hexdigest()


def stale_reason(name: str) -> str:
	'''Why a map's bake is out of date, or "" if it is current.'''
	meta_path = ROOT / "maps" / name / "map.json"
	if not meta_path.exists():
		return "never baked"
	meta = json.loads(meta_path.read_text())
	layers = ["land", "depth", "tree_depth", "water"] + (["cove_rocks"] if meta.get("coves") else [])
	if len(meta.get("views", [])) != len(FACINGS) - 1 or not all((ROOT / "maps" / name / f"{layer}{s}.png").exists() for layer in layers for s in FACINGS):
		return "a facing's files are missing"
	if meta.get("inputs") != input_hash(name):
		return "config, bake code or art changed"
	tmp = ROOT / "maps" / name / "check_board.json"
	land = dump_board(name, tmp)["land"]
	tmp.unlink()
	return "" if land == meta["land"] else "the generator now gives different land"


def dump_board(name: str, out: Path) -> dict:
	'''Runs the Godot generator for a map config and reads its board JSON.'''
	subprocess.run(["godot", "--headless", "--path", str(ROOT), "-s", "tools/dump_board.gd", "--", f"--map={name}", f"--out={out}"], check=True, capture_output=True)
	return json.loads(out.read_text())


def bake(name: str) -> Path:
	'''Renders every layer for one map config, for each facing.

	Args:
		name: A file name in configs/maps/, without .json.

	Returns:
		The output folder.
	'''
	out = ROOT / "maps" / name
	out.mkdir(parents=True, exist_ok=True)
	board = dump_board(name, out / "board.json")
	seed = board["config_seed"]	# seeds the tree scatter, as before configs
	w, h = board["width"], board["height"]
	cam = replace(load_cameras(ROOT / "art" / "art.json")["board"], light=lab.LIGHTS[LIGHT])
	block_h = lab.BLOCK_M * cam.ppm * np.sin(cam.elev)
	assert abs(lab.BLOCK_M * cam.ppm - BLOCK_PX[0]) < 1e-6 and abs(block_h - BLOCK_PX[1]) < 0.01, f"camera gives {lab.BLOCK_M * cam.ppm} x {block_h:.3f} px blocks, the game uses {BLOCK_PX}"
	pal = load_palette(ROOT / "art" / "palettes" / f"{PALETTE}.json")
	# the world, once, in the N frame: plane (0, 0) is N's bottom-left
	# pixel, board corner (-MARGIN, h + MARGIN)
	x0, y1 = -MARGIN, h + MARGIN
	f = lab.build_field(board, x0, y1, (w + 2 * MARGIN + 1, h + 2 * MARGIN + 1))
	force = beach_weight(f, board.get("beach", []), x0, y1)
	hgt, parts = lab.vary_shore(f, *lab.ledges_and_cliffs(f), force=force)
	coves = board.get("coves", [])
	rocks = beach_rocks(f, hgt, coves, force, x0, y1, seed)
	terrain = lab.land_mesh(f, hgt, parts, force, rocks)
	sprites = lab.tree_sprites(cam)
	atlas, first, cell, pivot = tree_atlas(sprites)
	rng = np.random.default_rng(seed)
	spots = list()
	for j in range(0, hgt.shape[0], 2):
		for i in range(0, hgt.shape[1], 2):
			kind = lab.pick_tree(f, hgt, parts, j, i, rng)
			if kind:
				spots.append((np.array([f.x[j, i] + rng.uniform(-0.4, 0.4), f.y[j, i] + rng.uniform(-0.4, 0.4), hgt[j, i]]), kind))
	spots.sort(key=lambda s: -s[0][1])
	picks = [int(rng.integers(0, len(sprites[kind]))) for _, kind in spots]	# drawn even for a cleared tree, so the others keep their looks
	sites = lighthouse_sites(f, hgt, parts, w, h, x0, y1)
	piles = cove_piles(f, hgt, coves, x0, y1, seed)
	wb = lab.shore_kind(f)[0]
	views = list()
	for k in range(len(FACINGS)):
		view = View.make(k, w, h)
		views.append(bake_view(out, view, cam, pal, terrain, f, hgt, force, wb, spots, picks, sprites, first, sites, piles, len(coves), w, h, seed))
	Image.fromarray(atlas, "RGBA").save(out / "trees.png")
	meta = {"seed": seed, "width": w, "height": h, "margin": MARGIN, "block_px": BLOCK_PX, "ppm": cam.ppm, "elevation_deg": cam.elevation_deg, "light": LIGHT, "palette": PALETTE, "land": board["land"], "beach": beach_blocks(f, parts, x0, y1, w, h), "lighthouses": views[0]["lighthouses"], "coves": coves, "cove_cell": COVE_CELL, "cove_pivot": COVE_PIVOT, "trees": views[0]["trees"], "tree_cell": cell, "tree_pivot": pivot, "tree_columns": TREE_COLUMNS, "views": views[1:], "inputs": input_hash(name)}
	(out / "map.json").write_text(json.dumps(meta))
	(out / "board.json").unlink()
	shutil.copy(ROOT / "configs" / "maps" / f"{name}.json", out / "map_config.json")
	return out


def bake_view(out: Path, view: View, cam, pal, terrain, f: "lab.Field", hgt: np.ndarray, force: np.ndarray | None, wb: np.ndarray, spots: list, picks: list[int], sprites: dict, first: dict[str, int], sites: list, piles: list, coves: int, w: int, h: int, seed: int) -> dict:
	'''Renders the N-frame world (bake()) as seen from one facing and
	writes its images (land, depth, tree_depth, water, cove_rocks, each
	with the view's suffix).

	Returns:
		The view's {"trees", "lighthouses"} for map.json.
	'''
	size, y1 = view.size, view.h + MARGIN
	m, t, dep, nrm = view.render(terrain, cam, pal)
	t = lab.edges(m, lab.texture(m, lab.detail(m, t, pal), pal), dep, nrm)
	land = np.array(colour(m, t, pal.lut))	# (height, width, 4)
	rgb, alpha = land[..., :3].copy(), land[..., 3].copy()
	dep = np.where(alpha > 0, dep, -1e9)
	towers = bake_lighthouses(rgb, dep, alpha, sites, f, cam, view, w, h, seed)
	# trees, far to near, as in the lab; the game draws them as sprites
	# (context section 39, I), so here they go into a list, and into a
	# second depth map only for x-raying what they hide
	seen = sorted(((view.turn(p), kind, pick) for (p, kind), pick in zip(spots, picks)), key=lambda s: -s[0][1])
	off = np.array(BLOCK_PX) * MARGIN
	trees, tree_dep, tree_alpha, scratch = list(), dep.copy(), alpha.copy(), np.zeros_like(rgb)
	for p, kind, pick in seen:
		x, up, d = cam.project(p)
		if any(cleared(p[0] - t["plane"][0], p[1] - t["plane"][1]) for t in towers):
			continue
		at = (round(x * cam.ppm), round(size[1] - up * cam.ppm))
		lab.paste(scratch, tree_dep, sprites[kind][pick], at, lab.TREE_PIVOT, d, tree_alpha)
		trees += [int(at[0] - off[0]), int(at[1] - off[1]), first[kind] + pick, round(float(depth_rows(np.array(d), cam, y1)), 3)]
	s = view.suffix
	Image.fromarray(np.dstack([rgb, alpha]).astype(np.uint8), "RGBA").save(out / f"land{s}.png")
	sheet = cove_rocks(piles, coves, dep, cam, view)
	if sheet is not None:
		Image.fromarray(sheet, "RGBA").save(out / f"cove_rocks{s}.png")
	save_depth(out / f"depth{s}.png", depth_rows(dep, cam, y1), alpha)
	save_depth(out / f"tree_depth{s}.png", depth_rows(tree_dep, cam, y1), tree_alpha)
	g, (hg, fg, wg) = view.field(f, hgt, force, wb)
	d, shade, beach = lab.water_data(g, hg, cam, cam.light_dir, size, fg, beach=wg)
	water = np.dstack([np.clip(d * 10, 0, 255), shade * 255, np.clip(beach, 0, 1) * 255]).astype(np.uint8)
	Image.fromarray(water, "RGB").save(out / f"water{s}.png")
	return {"trees": trees, "lighthouses": [{k: t[k] for k in ("style", "lamp", "foot")} for t in towers]}


if __name__ == "__main__":
	args = sys.argv[1:]
	names = [a for a in args if not a.startswith("--")]
	if names:
		for name in names:
			print("baked", bake(name))
	else:
		stale = {n: r for n in sorted(p.stem for p in (ROOT / "configs" / "maps").glob("*.json")) if (r := stale_reason(n))}
		for name, why in stale.items():
			print(f"stale: {name} ({why})")
			if "--check" not in args:
				print("baked", bake(name))
		if "--check" in args and stale:
			sys.exit(1)
