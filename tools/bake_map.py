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
	map.json	seed, sizes, camera and the board's land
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
	for p, kind in spots:
		x, up, d = cam.project(p)
		options = sprites[kind]
		lab.paste(rgb, dep, options[int(rng.integers(0, len(options)))], (round(x * cam.ppm), round(size[1] - up * cam.ppm)), lab.TREE_PIVOT, d, alpha)
	Image.fromarray(np.dstack([rgb, alpha]).astype(np.uint8), "RGBA").save(out / "land.png")
	# depth: the ground row with the same camera depth (depth = -y cos e for
	# ground points), in board corner rows (block b spans rows b..b+1)
	row = y1 - (-dep / np.cos(cam.elev)) / lab.BLOCK_M
	v = np.where(alpha > 0, np.clip(np.round((row + MARGIN) * 1000), 0, 65535), 0).astype(np.uint32)
	Image.fromarray(np.dstack([v >> 8, v & 255, np.zeros_like(v)]).astype(np.uint8), "RGB").save(out / "depth.png")
	d, shade, beach = lab.water_data(f, hgt, cam, cam.light_dir, size, force)
	water = np.dstack([np.clip(d * 10, 0, 255), shade * 255, np.clip(beach, 0, 1) * 255]).astype(np.uint8)
	Image.fromarray(water, "RGB").save(out / "water.png")
	meta = {"seed": seed, "width": w, "height": h, "margin": MARGIN, "block_px": BLOCK_PX, "ppm": cam.ppm, "elevation_deg": cam.elevation_deg, "light": LIGHT, "palette": PALETTE, "land": board["land"], "beach": beach_blocks(f, parts, x0, y1, w, h), "inputs": input_hash(name)}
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
