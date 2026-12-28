'''Terrain tile: one height step of ground in one art cell (half a block).

The case is a marching-squares code: which of the cell's four corners are at
or above this step. Bit 0 near-left, 1 near-right, 2 far-right, 3 far-left.
The shape cuts each mixed edge at its midpoint, so neighbouring tiles always
meet. A tile is a slab one step thick; Godot stacks one per step, back to
front. Faces appear only on the cuts: a neighbour always covers the cell's
own edges.
'''
import numpy as np

from pixgen.raster_mesh import Mesh

TERRAIN = ("granite", "beach", "meadow", "forest")	# index = tile "top" axis value

# art cell in whole pixels for the board camera (10 px/m at 35 degrees): 16 px
# wide, 9 px deep on screen (half a 32 x 18 px block), a step 6 px tall.
# Copied from Mudskipper's slab, which took these from islands/island.py
PPM = 10
ELEV = np.radians(35)
CELL_X = 16 / PPM
CELL_Y = 9 / (PPM * np.sin(ELEV))
LEVEL = 6 / (PPM * np.cos(ELEV))

CORNERS = ((0, 0), (CELL_X, 0), (CELL_X, CELL_Y), (0, CELL_Y))


def shape(case: int) -> list[tuple[float, float]]:
	'''The tile's top outline, walking round the cell.

	Args:
		case: Marching-squares code, 1 to 15.

	Returns:
		Convex polygon in metres; saddle cases join their two corners.
	'''
	inside = list(bool(case >> i & 1) for i in range(4))
	out = list()
	for i in range(4):
		a, b = np.array(CORNERS[i]), np.array(CORNERS[(i + 1) % 4])
		if inside[i]:
			out.append(tuple(a))
		if inside[i] != inside[(i + 1) % 4]:
			out.append(tuple((a + b) / 2))
	return out


def on_cell_edge(p: tuple, q: tuple) -> bool:
	'''True if the segment pq lies along one side of the cell.'''
	return any(abs(p[k] - v) < 1e-9 and abs(q[k] - v) < 1e-9 for k, v in ((0, 0), (0, CELL_X), (1, 0), (1, CELL_Y)))


def geometry(params: dict) -> Mesh:
	'''One slab tile.

	Args:
		params: {"top": index into TERRAIN, "case": marching-squares code}.

	Returns:
		Mesh with the cell's near-left corner at the slab's base as origin.
	'''
	poly = shape(int(params["case"]))
	top = TERRAIN[int(params["top"])]
	tris = list(((*poly[0], LEVEL), (*poly[i], LEVEL), (*poly[i + 1], LEVEL), top) for i in range(1, len(poly) - 1))
	for p, q in zip(poly, poly[1:] + poly[:1]):
		if not on_cell_edge(p, q):
			tris.append(((*p, 0.0), (*q, 0.0), (*q, LEVEL), "cliff"))
			tris.append(((*p, 0.0), (*q, LEVEL), (*p, LEVEL), "cliff"))
	return Mesh(tris=tris, lines=list(), yaw=np.pi / 2, roll=0.0, tone_steps=(0.45, 0.85), outline_step=0.6)
