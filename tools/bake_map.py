'''Bakes preset maps: the chosen island look rendered offline for a map config.

The game regenerates the board from the config (core/map_gen.gd is
deterministic) and draws these layers on it; map.json keeps the land so the
game can check the two agree.

Writes maps/<name>/ for configs/maps/<name>.json:
	land.png	land, rocks and trees, RGBA; alpha marks land
	depth.png	per land pixel, the board row a boat must be south of to be
		drawn in front of it: (row + margin) * 1000 as R * 256 + G
	water.png	per pixel of the water plane: R metres out from the coast
		* 10, G island shadow, B beach weight
	map.json	seed, sizes, camera, the board's land and the lighthouses
		(style, lamp and foot in world px, for the night light)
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
		# outline pixels grown past the silhouette take their neighbour's depth
		for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
			d = np.where((m >= 0) & (d < -1e8), np.maximum(d, _shift(d, dy, dx, -1e9)), d)
		img = np.array(colour(m, t, pal.lut))
		x, up, d0 = cam.project(p)
		ax, ay = int(round(x * cam.ppm)) - pivot[0], int(round(rgb.shape[0] - up * cam.ppm)) - pivot[1]
		for jj in range(canvas[1]):
			for ii in range(canvas[0]):
				yy, xx = ay + jj, ax + ii
				if m[jj, ii] < 0 or not (0 <= yy < rgb.shape[0] and 0 <= xx < rgb.shape[1]):
					continue
				dd = d[jj, ii] + d0
				if dd >= dep[yy, xx] - 0.05:
					rgb[yy, xx] = img[jj, ii, :3]
					alpha[yy, xx] = 255
					# the depth map wants ground depth (as for trees, which
					# take their foot's): this pixel's plane y from its screen
					# height and true depth, at the foot's height
					yw = (rgb.shape[0] - yy) / cam.ppm * se - dd * ce
					dep[yy, xx] = -yw * ce + ground * se
		lamp = p + np.array([0.0, 0.0, lamp_z[style] * LIGHTHOUSE_SCALE])
		lx, lup, _ = cam.project(lamp)
		off = np.array(BLOCK_PX) * MARGIN
		out.append({"style": style, "lamp": [round(lx * cam.ppm - off[0], 1), round(rgb.shape[0] - lup * cam.ppm - off[1], 1)], "foot": [round(x * cam.ppm - off[0], 1), round(rgb.shape[0] - up * cam.ppm - off[1], 1)], "plane": [float(p[0]), float(p[1])]})
	return out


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
	m, t, dep, _ = mesh_buffers(lab.land_mesh(f, hgt, parts, force), cam, pal, size, (0, size[1]))
	t = lab.detail(m, t, pal)
	land = np.array(colour(m, t, pal.lut))	# (height, width, 4)
	rgb, alpha = land[..., :3].copy(), land[..., 3].copy()
	dep = np.where(alpha > 0, dep, -1e9)
	# trees, far to near, as in the lab
	sprites = lab.tree_sprites(cam)
	rng = np.random.default_rng(seed)
	spots = list()
	for j in range(0, hgt.shape[0], 2):
		for i in range(0, hgt.shape[1], 2):
			kind = lab.pick_tree(f, hgt, parts, j, i, rng)
			if kind:
				spots.append((np.array([f.x[j, i] + rng.uniform(-0.4, 0.4), f.y[j, i] + rng.uniform(-0.4, 0.4), hgt[j, i]]), kind))
	spots.sort(key=lambda s: -s[0][1])
	towers = bake_lighthouses(rgb, dep, alpha, f, hgt, parts, cam, w, h, x0, y1, seed)
	for p, kind in spots:
		x, up, d = cam.project(p)
		options = sprites[kind]
		pick = int(rng.integers(0, len(options)))	# drawn even for a cleared tree, so the others keep their looks
		if any(cleared(p[0] - t["plane"][0], p[1] - t["plane"][1]) for t in towers):
			continue
		lab.paste(rgb, dep, options[pick], (round(x * cam.ppm), round(size[1] - up * cam.ppm)), lab.TREE_PIVOT, d, alpha)
	Image.fromarray(np.dstack([rgb, alpha]).astype(np.uint8), "RGBA").save(out / "land.png")
	# depth: the ground row with the same camera depth (depth = -y cos e for
	# ground points), in board corner rows (block b spans rows b..b+1)
	row = y1 - (-dep / np.cos(cam.elev)) / lab.BLOCK_M
	v = np.where(alpha > 0, np.clip(np.round((row + MARGIN) * 1000), 0, 65535), 0).astype(np.uint32)
	Image.fromarray(np.dstack([v >> 8, v & 255, np.zeros_like(v)]).astype(np.uint8), "RGB").save(out / "depth.png")
	d, shade, beach = lab.water_data(f, hgt, cam, cam.light_dir, size, force)
	water = np.dstack([np.clip(d * 10, 0, 255), shade * 255, np.clip(beach, 0, 1) * 255]).astype(np.uint8)
	Image.fromarray(water, "RGB").save(out / "water.png")
	meta = {"seed": seed, "width": w, "height": h, "margin": MARGIN, "block_px": BLOCK_PX, "ppm": cam.ppm, "elevation_deg": cam.elevation_deg, "light": LIGHT, "palette": PALETTE, "land": board["land"], "beach": beach_blocks(f, parts, x0, y1, w, h), "lighthouses": [{k: t[k] for k in ("style", "lamp", "foot")} for t in towers], "inputs": input_hash(name)}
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
