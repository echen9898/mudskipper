'''Maine lighthouses in five styles (context section 39, groups G and I).

0 white cone (Portland Head), 1 black-and-white bands, 2 square tower on a
keeper's house (Prospect Harbor), 3 red brick with a keeper's house, 4 squat
granite (Saddleback Ledge). Each has a gallery with a rail, a lantern room
and a cap; most have a keeper's house or an oil house beside them.

Shrunk from life the way trees and islands are (a real tower is 10 to 25 m):
about 4 to 6 m to the cap, so a lighthouse stands a little over the trees.
Built in the world frame (x east, y north, z up; yaw pi/2 is identity); the
houses sit landward of the tower, to the north-west, so the tower faces the
viewer and the sea. The bake (tools/bake_map.py) renders them with the
board camera and the map's light and pastes them into the land.
'''
import numpy as np

from pixgen.raster_mesh import Mesh

SEGMENTS = 16
# per style: tower height to the gallery, base and top radius, body part,
# polygon sides (4 for a square tower), keeper's house or not
STYLES = [
	(4.4, 0.72, 0.48, "white", SEGMENTS, "oil"),
	(4.9, 0.72, 0.5, "white", SEGMENTS, "keeper"),
	(2.2, 0.5, 0.5, "white", 4, "attached"),
	(4.1, 0.75, 0.55, "brick", SEGMENTS, "keeper"),
	(2.8, 1.0, 0.82, "stone", SEGMENTS, ""),
]
LAMP_Z = [s[0] + 0.55 for s in STYLES]	# lantern room centre above the foot, m (index 2 adds its house below)
LAMP_Z[2] += 2.0


def frustum(r0: float, r1: float, z0: float, z1: float, part: str, n: int, turn: float = 0.0) -> list[tuple]:
	'''Side of a cone frustum about the z axis (a square tower when n is 4).'''
	a = np.linspace(0, 2 * np.pi, n + 1) + turn
	tris = list()
	for i in range(n):
		p0, p1 = (np.cos(a[i]), np.sin(a[i])), (np.cos(a[i + 1]), np.sin(a[i + 1]))
		b0, b1 = (r0 * p0[0], r0 * p0[1], z0), (r0 * p1[0], r0 * p1[1], z0)
		t0, t1 = (r1 * p0[0], r1 * p0[1], z1), (r1 * p1[0], r1 * p1[1], z1)
		tris.append((b0, b1, t1, part))
		tris.append((b0, t1, t0, part))
	return tris


def disc(r: float, z: float, part: str, n: int, turn: float = 0.0) -> list[tuple]:
	'''A flat polygon at height z.'''
	a = np.linspace(0, 2 * np.pi, n + 1) + turn
	return list(((0.0, 0.0, z), (r * np.cos(a[i]), r * np.sin(a[i]), z), (r * np.cos(a[i + 1]), r * np.sin(a[i + 1]), z), part) for i in range(n))


def cone(r: float, z0: float, z1: float, part: str, n: int, turn: float = 0.0) -> list[tuple]:
	'''A cone roof.'''
	a = np.linspace(0, 2 * np.pi, n + 1) + turn
	return list(((0.0, 0.0, z1), (r * np.cos(a[i]), r * np.sin(a[i]), z0), (r * np.cos(a[i + 1]), r * np.sin(a[i + 1]), z0), part) for i in range(n))


def box(lo: tuple, hi: tuple, part: str) -> list[tuple]:
	'''An axis-aligned box's four walls and top.'''
	(x0, y0, z0), (x1, y1, z1) = lo, hi
	c = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
	tris = list()
	for i in range(4):
		(ax, ay), (bx, by) = c[i], c[(i + 1) % 4]
		tris.append(((ax, ay, z0), (bx, by, z0), (bx, by, z1), part))
		tris.append(((ax, ay, z0), (bx, by, z1), (ax, ay, z1), part))
	tris.append(((x0, y0, z1), (x1, y0, z1), (x1, y1, z1), part))
	tris.append(((x0, y0, z1), (x1, y1, z1), (x0, y1, z1), part))
	return tris


def house(cx: float, cy: float, w: float, d: float, h: float, roof: float, along_x: bool = True) -> list[tuple]:
	'''A Cape-style keeper's house: clapboard walls, a gable roof with a small
	overhang, a brick chimney. Ridge along x (or y), centred on (cx, cy).'''
	tris = box((cx - w / 2, cy - d / 2, 0.0), (cx + w / 2, cy + d / 2, h), "house")
	o = 0.12
	if along_x:
		e0, e1 = (cx - w / 2 - o, cy - d / 2 - o, h), (cx + w / 2 + o, cy - d / 2 - o, h)
		e2, e3 = (cx + w / 2 + o, cy + d / 2 + o, h), (cx - w / 2 - o, cy + d / 2 + o, h)
		r0, r1 = (cx - w / 2 - o, cy, h + roof), (cx + w / 2 + o, cy, h + roof)
		tris += [(e0, e1, r1, "roof"), (e0, r1, r0, "roof"), (e3, r0, r1, "roof"), (e3, r1, e2, "roof")]
		g = [((cx - w / 2, cy - d / 2, h), (cx - w / 2, cy + d / 2, h), (cx - w / 2, cy, h + roof)), ((cx + w / 2, cy - d / 2, h), (cx + w / 2, cy + d / 2, h), (cx + w / 2, cy, h + roof))]
	else:
		e0, e1 = (cx - w / 2 - o, cy - d / 2 - o, h), (cx - w / 2 - o, cy + d / 2 + o, h)
		e2, e3 = (cx + w / 2 + o, cy + d / 2 + o, h), (cx + w / 2 + o, cy - d / 2 - o, h)
		r0, r1 = (cx, cy - d / 2 - o, h + roof), (cx, cy + d / 2 + o, h + roof)
		tris += [(e0, e1, r1, "roof"), (e0, r1, r0, "roof"), (e3, r0, r1, "roof"), (e3, r1, e2, "roof")]
		g = [((cx - w / 2, cy - d / 2, h), (cx + w / 2, cy - d / 2, h), (cx, cy - d / 2, h + roof)), ((cx - w / 2, cy + d / 2, h), (cx + w / 2, cy + d / 2, h), (cx, cy + d / 2, h + roof))]
	tris += [(*t, "house") for t in g]
	ch = (cx + w * 0.25, cy, 0.0) if along_x else (cx, cy + d * 0.25, 0.0)
	tris += box((ch[0] - 0.14, ch[1] - 0.14, h), (ch[0] + 0.14, ch[1] + 0.14, h + roof + 0.35), "chimney")
	return tris


def bands(r0: float, r1: float, h: float, n: int) -> list[tuple]:
	'''The banded tower: white and black rings, white at the foot.'''
	tris = list()
	k = 5
	for i in range(k):
		z0, z1 = h * i / k, h * (i + 1) / k
		w0, w1 = r0 + (r1 - r0) * i / k, r0 + (r1 - r0) * (i + 1) / k
		tris += frustum(w0, w1, z0, z1, "black" if i % 2 else "white", n)
	return tris


def windows(r0: float, r1: float, h: float, n: int, faces: list[float]) -> list[tuple]:
	'''A door at the foot and small windows up the tower on the given
	headings (radians from east), standing just proud of the wall.'''
	tris = list()
	def pane(a: float, z: float, w: float, hh: float, part: str) -> None:
		r = r0 + (r1 - r0) * z / h + 0.03
		c, s = np.cos(a), np.sin(a)
		tx, ty = -s * w / 2, c * w / 2
		p = [(r * c - tx, r * s - ty, z), (r * c + tx, r * s + ty, z), (r * c + tx, r * s + ty, z + hh), (r * c - tx, r * s - ty, z + hh)]
		tris.append((p[0], p[1], p[2], part))
		tris.append((p[0], p[2], p[3], part))
	pane(faces[0], 0.0, 0.32, 0.6, "door")
	for j, a in enumerate(faces):
		for z in np.arange(1.4 + 0.5 * j, h - 0.6, 1.3):
			pane(a, z, 0.18, 0.3, "window")
	return tris


def lantern(r: float, z: float, cap: str) -> list[tuple]:
	'''Gallery deck and rail, the glazed lantern room, its cap and vent.'''
	tris = disc(r + 0.18, z, "deck", SEGMENTS) + frustum(r + 0.18, r + 0.18, z - 0.1, z, "iron", SEGMENTS)
	tris += frustum(r + 0.17, r + 0.17, z + 0.26, z + 0.31, "iron", SEGMENTS)	# rail
	rl = r * 0.72
	tris += frustum(rl, rl, z, z + 0.15, "iron", 8)
	tris += frustum(rl, rl, z + 0.15, z + 0.75, "glass", 8)
	tris += cone(rl + 0.1, z + 0.75, z + 1.15, cap, 8)
	tris += frustum(0.07, 0.07, z + 1.1, z + 1.3, "iron", 6) + cone(0.12, z + 1.3, z + 1.42, "iron", 6)
	return tris


def geometry(params: dict) -> Mesh:
	'''One lighthouse, its tower's foot at the origin.

	Args:
		params: {"style": 0..4}.

	Returns:
		The mesh, in the world frame.
	'''
	style = int(params.get("style", 0))
	h, r0, r1, body, n, extra = STYLES[style]
	front = -np.pi / 2 - 0.35	# the door faces the viewer, a little to the light
	tris = list()
	base = 0.0
	if extra == "attached":	# square tower riding on the front gable of the house
		tris += house(-1.5, 0.75, 3.0, 1.8, 1.7, 1.1)
		base = 2.0
		tris += frustum(0.5 * 1.41, 0.5 * 1.41, -0.4, base, "white", 4, np.pi / 4)
		tris += box((-0.16, -0.54, 0.0), (0.16, -0.5, 0.6), "door")
	elif extra == "keeper":
		tris += house(-2.1, 1.3, 2.4, 1.7, 1.5, 1.1)
		tris += box((-0.9, 0.35, -0.3), (-0.2, 0.75, 1.3), "white")	# covered way to the tower
	elif extra == "oil":
		tris += house(-1.3, 1.1, 0.9, 0.8, 0.8, 0.5)
	tris += disc(r0 + 0.12, 0.05, "stone", n, np.pi / 4 if n == 4 else 0.0) + frustum(r0 + 0.12, r0 + 0.12, -0.4, 0.05, "stone", n, np.pi / 4 if n == 4 else 0.0)	# footing, sunk into the ground
	turn = np.pi / 4 if n == 4 else 0.0
	if style == 1:
		tris += bands(r0, r1, h, n)
	else:
		tris += frustum(r0 * (1.41 if n == 4 else 1), r1 * (1.41 if n == 4 else 1), base, base + h, body, n, turn)
	if n != 4:
		tris += windows(r0, r1, h, n, [front, front + 2.3])
	else:
		tris += box((-0.12, -0.54, base + 0.8), (0.12, -0.5, base + 1.15), "window")
	tris += lantern(r1 * (1.15 if n == 4 else 1), base + h, "iron" if body == "stone" else "cap")
	parts = {"glass"}
	return Mesh(tris=tris, lines=list(), yaw=np.pi / 2, roll=0.0, tone_steps=(0.3, 0.72), outline_step=0.3, soft_parts={p: (0.5, 0.3) for p in parts})
