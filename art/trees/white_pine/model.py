'''An eastern white pine, about 8 m: a tall, lopsided crown of flat plumes.

Stands alone above the spruce. Its look comes from a few wide, flat clouds of
needles held out on one side of a bare trunk.
'''
import numpy as np

from pixgen.raster_mesh import Mesh
from trees.parts import blob, trunk

# plumes: (height, reach out from the trunk, angle round it, half-width)
PLUMES = ((3.4, 1.5, 0.3, 1.2), (4.3, 1.3, 2.4, 0.9), (5.0, 1.7, 1.0, 1.3), (5.9, 1.0, 3.8, 0.9), (6.5, 1.4, 0.6, 1.0), (7.3, 0.4, 1.8, 0.7))


def geometry(params: dict) -> Mesh:
	'''The tree, standing at the origin.

	Args:
		params: No axes yet.

	Returns:
		Mesh with its foot at the origin.
	'''
	rng = np.random.default_rng(7)
	top = (0.15, 0.05, 7.3)
	tris = trunk((0, 0, 0), top, 0.2, 0.08)
	for z, reach, ang, w in PLUMES:
		c = (reach * np.cos(ang), reach * np.sin(ang), z)
		tris += trunk((0, 0, z - 0.2), c, 0.06, 0.04)	# the branch
		tris += blob(c, (w * 0.8, w * 1.2, 0.32), rng, 0.22, "needles", lat=4, lon=9)
	return Mesh(tris=tris, lines=list(), yaw=0.0, roll=0.0, tone_steps=(0.3, 0.7), outline_step=0.15)
