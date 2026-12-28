'''A red spruce, about 6 m: stacked ragged cones on a short trunk.

Shrunk from real spruce (often 15 m or more) the same way islands are, so it
fits the world view. One frame for now; swaying in the wind comes later.
'''
import numpy as np

from pixgen.raster_mesh import Mesh

TIERS = 6
SEGMENTS = 14


def geometry(params: dict) -> Mesh:
	'''The tree, standing at the origin.

	Args:
		params: No axes yet.

	Returns:
		Mesh with its foot at the origin.
	'''
	rng = np.random.default_rng(3)	# fixed, so the tree is the same every build
	tris = list()
	for k in range(TIERS):
		f = k / (TIERS - 1)
		z0 = 0.8 + 4.2 * f
		r = 1.7 - 1.25 * f
		apex = (0.0, 0.0, z0 + 1.5 - 0.3 * f)
		ang = np.linspace(0, 2 * np.pi, SEGMENTS + 1) + k * 0.4
		# ragged hem: every other point droops and sticks out
		rr = r * (1 + 0.18 * (np.arange(SEGMENTS + 1) % 2) + rng.uniform(-0.08, 0.08, SEGMENTS + 1))
		rr[-1] = rr[0]
		zz = z0 - 0.25 * (np.arange(SEGMENTS + 1) % 2)
		zz[-1] = zz[0]
		ring = list((rr[i] * np.cos(ang[i]), rr[i] * np.sin(ang[i]), zz[i]) for i in range(SEGMENTS + 1))
		tris.extend((apex, ring[i], ring[i + 1], "needles") for i in range(SEGMENTS))
	a = np.linspace(0, 2 * np.pi, 7)
	for i in range(6):
		p, q = (0.15 * np.cos(a[i]), 0.15 * np.sin(a[i])), (0.15 * np.cos(a[i + 1]), 0.15 * np.sin(a[i + 1]))
		tris.append(((*p, 0.0), (*q, 0.0), (*q, 1.2), "trunk"))
		tris.append(((*p, 0.0), (*q, 1.2), (*p, 1.2), "trunk"))
	return Mesh(tris=tris, lines=list(), yaw=0.0, roll=0.0, tone_steps=(0.25, 0.7), outline_step=0.15)
