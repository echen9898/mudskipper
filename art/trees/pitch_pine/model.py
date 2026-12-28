'''A pitch pine, about 3.5 m: short, crooked, scraggly.

Grows where nothing else will: exposed ledges and headlands. A leaning,
kinked trunk with a few small, uneven tufts.
'''
import numpy as np

from pixgen.raster_mesh import Mesh
from trees.parts import blob, trunk


def geometry(params: dict) -> Mesh:
	'''The tree, standing at the origin.

	Args:
		params: No axes yet.

	Returns:
		Mesh with its foot at the origin.
	'''
	rng = np.random.default_rng(13)
	kink, top = (0.1, 0.5, 1.6), (0.3, 0.2, 3.0)	# x points at the camera
	tris = trunk((0, 0, 0), kink, 0.16, 0.12)
	tris += trunk(kink, top, 0.12, 0.07)
	tris += trunk(kink, (-0.2, 1.3, 2.3), 0.07, 0.04)	# a side limb
	for c, r in (((0.3, 0.2, 3.2), (0.7, 0.8, 0.45)), ((-0.2, 1.4, 2.45), (0.5, 0.6, 0.35)), ((0.25, -0.35, 2.5), (0.45, 0.5, 0.35))):
		tris += blob(c, r, rng, 0.25, "needles", lat=4, lon=8)
	return Mesh(tris=tris, lines=list(), yaw=0.0, roll=0.0, tone_steps=(0.3, 0.7), outline_step=0.15)
