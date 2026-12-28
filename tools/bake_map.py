'''Bakes preset maps: the chosen island look rendered offline for a map config.

The game regenerates the board from the config (core/map_gen.gd is
deterministic) and draws these layers on it; map.json keeps the land so the
game can check the two agree.

Writes maps/<name>/ for configs/maps/<name>.json:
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
from dataclasses import replace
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


def bake_lighthouses(rgb: np.ndarray, dep: np.ndarray, alpha: np.ndarray, f: "lab.Field", hgt: np.ndarray, parts: np.ndarray, cam, w: int, h: int, x0: float, y1: float, seed: int) -> list[dict]:
	'''Renders the lighthouses into the land, in 3D: each pixel of the
	model is drawn only where it is nearer the camera than the terrain
	there, so the footing sinks into the grass and a rise in front hides
	the foot. Drawn pixels become land with the model's depth, so trees
	and the game's boats sort against them.

	Returns:
		Per lighthouse: style 0..4, and the lamp and the tower's foot in
		world px (block b's corner at b * BLOCK_PX).
	'''
	pal = load_palette(ROOT / "art" / "palettes" / "lighthouse-painterly.json")
	styles = np.random.default_rng([seed, w, h]).permutation(5)	# different styles on one map, and maps of one seed differ
	lamp_z = lab.load_model("lighthouses").LAMP_Z
	ce, se = np.cos(cam.elev), np.sin(cam.elev)
	canvas, pivot = (120, 120), (70, 100)
	out = list()
	for n, (j, i, ground) in enumerate(lighthouse_sites(f, hgt, parts, w, h, x0, y1)):
		style = int(styles[n])
		p = np.array([f.x[j, i], f.y[j, i], ground])
		m, t, d, _ = mesh_buffers(lab.model_mesh("lighthouses", {"style": style}, LIGHTHOUSE_SCALE), cam, pal, canvas, pivot)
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


def cove_rocks(dep: np.ndarray, f: "lab.Field", hgt: np.ndarray, coves: list[list[int]], cam, x0: float, y1: float, seed: int) -> np.ndarray | None:
	'''A little pile of boulders along each cove's shore (context section
	39, H), rendered as in the land and drawn only where nearer the camera
	than the terrain (dep, the land's depth with trees). The game shows a
	cove's pile when its voyage leaves the cove empty, so the notch reads as
	rocky, not a campsite; the bake can't know which coves those are, since
	the voyage picks campsites.

	Returns:
		cove_rocks.png's pixels, RGBA: cove k's sprite in the k-th
		COVE_CELL along one row, its cove block's centre at COVE_PIVOT; None
		without coves.
	'''
	if not coves:
		return None
	pal = load_palette(ROOT / "art" / "palettes" / f"{PALETTE}.json")
	gx, gy = board_xy(f, x0, y1)
	sheet = np.zeros((COVE_CELL[1], COVE_CELL[0] * len(coves), 4), np.uint8)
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
		if not tris:
			continue
		mesh = lab.Mesh(tris=tris, lines=list(), yaw=np.pi / 2, roll=0.0, tone_steps=(0.45, 0.85), outline_step=0.6, waterline_parts={"granite"})
		m, t, d, _ = mesh_buffers(mesh, cam, pal, COVE_CELL, COVE_PIVOT)
		img = np.array(colour(m, t, pal.lut))
		x, up, d0 = cam.project(centre)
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
	'''Renders every layer for one map config.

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
	size = ((w + 2 * MARGIN) * BLOCK_PX[0], (h + 2 * MARGIN) * BLOCK_PX[1])
	# plane (0, 0) is the image's bottom-left pixel: board corner (-MARGIN, h + MARGIN)
	x0, y1 = -MARGIN, h + MARGIN
	f = lab.build_field(board, x0, y1, (w + 2 * MARGIN + 1, h + 2 * MARGIN + 1))
	force = beach_weight(f, board.get("beach", []), x0, y1)
	hgt, parts = lab.vary_shore(f, *lab.ledges_and_cliffs(f), force=force)
	coves = board.get("coves", [])
	rocks = beach_rocks(f, hgt, coves, force, x0, y1, seed)
	m, t, dep, nrm = mesh_buffers(lab.land_mesh(f, hgt, parts, force, rocks), cam, pal, size, (0, size[1]))
	t = lab.edges(m, lab.texture(m, lab.detail(m, t, pal), pal), dep, nrm)
	land = np.array(colour(m, t, pal.lut))	# (height, width, 4)
	rgb, alpha = land[..., :3].copy(), land[..., 3].copy()
	dep = np.where(alpha > 0, dep, -1e9)
	# trees, far to near, as in the lab; the game draws them as sprites
	# (context section 39, I), so here they go into a list, and into a
	# second depth map only for x-raying what they hide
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
	towers = bake_lighthouses(rgb, dep, alpha, f, hgt, parts, cam, w, h, x0, y1, seed)
	off = np.array(BLOCK_PX) * MARGIN
	trees, tree_dep, tree_alpha, scratch = list(), dep.copy(), alpha.copy(), np.zeros_like(rgb)
	for p, kind in spots:
		x, up, d = cam.project(p)
		options = sprites[kind]
		pick = int(rng.integers(0, len(options)))	# drawn even for a cleared tree, so the others keep their looks
		if any(cleared(p[0] - t["plane"][0], p[1] - t["plane"][1]) for t in towers):
			continue
		at = (round(x * cam.ppm), round(size[1] - up * cam.ppm))
		lab.paste(scratch, tree_dep, options[pick], at, lab.TREE_PIVOT, d, tree_alpha)
		trees += [int(at[0] - off[0]), int(at[1] - off[1]), first[kind] + pick, round(float(depth_rows(np.array(d), cam, y1)), 3)]
	Image.fromarray(np.dstack([rgb, alpha]).astype(np.uint8), "RGBA").save(out / "land.png")
	Image.fromarray(atlas, "RGBA").save(out / "trees.png")
	sheet = cove_rocks(dep, f, hgt, coves, cam, x0, y1, seed)
	if sheet is not None:
		Image.fromarray(sheet, "RGBA").save(out / "cove_rocks.png")
	save_depth(out / "depth.png", depth_rows(dep, cam, y1), alpha)
	save_depth(out / "tree_depth.png", depth_rows(tree_dep, cam, y1), tree_alpha)
	d, shade, beach = lab.water_data(f, hgt, cam, cam.light_dir, size, force)
	water = np.dstack([np.clip(d * 10, 0, 255), shade * 255, np.clip(beach, 0, 1) * 255]).astype(np.uint8)
	Image.fromarray(water, "RGB").save(out / "water.png")
	meta = {"seed": seed, "width": w, "height": h, "margin": MARGIN, "block_px": BLOCK_PX, "ppm": cam.ppm, "elevation_deg": cam.elevation_deg, "light": LIGHT, "palette": PALETTE, "land": board["land"], "beach": beach_blocks(f, parts, x0, y1, w, h), "lighthouses": [{k: t[k] for k in ("style", "lamp", "foot")} for t in towers], "coves": coves, "cove_cell": COVE_CELL, "cove_pivot": COVE_PIVOT, "trees": trees, "tree_cell": cell, "tree_pivot": pivot, "tree_columns": TREE_COLUMNS, "inputs": input_hash(name)}
	(out / "map.json").write_text(json.dumps(meta))
	(out / "board.json").unlink()
	shutil.copy(ROOT / "configs" / "maps" / f"{name}.json", out / "map_config.json")
	return out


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
