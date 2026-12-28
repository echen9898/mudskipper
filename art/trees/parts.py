'''Mesh pieces shared by the tree models: tapered trunks, cone tiers, lumpy
blobs. Each returns a list of (a, b, c, part) triangles in metres, z up.'''
import numpy as np


def trunk(base: tuple, top: tuple, r0: float, r1: float, part: str = "trunk", sides: int = 6) -> list[tuple]:
	'''A tapered prism from base to top; leaning if top is offset.

	Args:
		base: (x, y, z) of the foot.
		top: (x, y, z) of the top.
		r0: Radius at the foot.
		r1: Radius at the top.
		part: Palette part name.
		sides: Number of faces round.

	Returns:
		Triangles.
	'''
	a = np.linspace(0, 2 * np.pi, sides + 1)
	b, t = np.array(base, float), np.array(top, float)
	ring = lambda c, r, k: tuple(c + (r * np.cos(a[k]), r * np.sin(a[k]), 0.0))
	tris = list()
	for k in range(sides):
		p0, q0, p1, q1 = ring(b, r0, k), ring(b, r0, k + 1), ring(t, r1, k), ring(t, r1, k + 1)
		tris.append((p0, q0, q1, part))
		tris.append((p0, q1, p1, part))
	return tris


def cone(z0: float, r: float, height: float, rng: np.random.Generator, ragged: float, droop: float, part: str = "needles", segments: int = 14, phase: float = 0.0, centre: tuple = (0.0, 0.0)) -> list[tuple]:
	'''One cone tier: an apex over a ring, with a ragged, drooping hem.

	Args:
		z0: Hem height.
		r: Hem radius.
		height: Apex above the hem.
		rng: Random source, so the shape is fixed per seed.
		ragged: How far every other hem point sticks out, as a fraction of r.
		droop: How far every other hem point hangs down, in metres.
		part: Palette part name.
		segments: Points round the hem.
		phase: Turn of the ring, so stacked tiers don't line up.
		centre: (x, y) of the axis.

	Returns:
		Triangles.
	'''
	ang = np.linspace(0, 2 * np.pi, segments + 1) + phase
	odd = np.arange(segments + 1) % 2
	rr = r * (1 + ragged * odd + rng.uniform(-0.08, 0.08, segments + 1))
	zz = z0 - droop * odd
	rr[-1], zz[-1] = rr[0], zz[0]
	cx, cy = centre
	ring = list((cx + rr[i] * np.cos(ang[i]), cy + rr[i] * np.sin(ang[i]), zz[i]) for i in range(segments + 1))
	apex = (cx, cy, z0 + height)
	return list((apex, ring[i], ring[i + 1], part) for i in range(segments))


def blob(centre: tuple, radii: tuple, rng: np.random.Generator, lump: float, part: str, lat: int = 5, lon: int = 9) -> list[tuple]:
	'''A lumpy ellipsoid: a coarse UV sphere with each vertex pushed in or out.

	Args:
		centre: (x, y, z).
		radii: (rx, ry, rz).
		rng: Random source.
		lump: Radius jitter as a fraction (0.2 is very lumpy).
		part: Palette part name.
		lat: Rings from pole to pole.
		lon: Points round each ring.

	Returns:
		Triangles.
	'''
	c, rad = np.array(centre, float), np.array(radii, float)
	th = np.linspace(0, np.pi, lat + 1)
	ph = np.linspace(0, 2 * np.pi, lon + 1)
	k = 1 + rng.uniform(-lump, lump, (lat + 1, lon + 1))
	k[:, -1] = k[:, 0]
	k[0, :], k[-1, :] = k[0, 0], k[-1, 0]
	v = lambda i, j: tuple(c + rad * k[i, j] * (np.sin(th[i]) * np.cos(ph[j]), np.sin(th[i]) * np.sin(ph[j]), np.cos(th[i])))
	tris = list()
	for i in range(lat):
		for j in range(lon):
			if i > 0:
				tris.append((v(i, j), v(i, j + 1), v(i + 1, j + 1), part))
			if i < lat - 1:
				tris.append((v(i, j), v(i + 1, j + 1), v(i + 1, j), part))
	return tris
