'''A paper birch, about 5.5 m: white stems under a rounded, light crown.

Brightens forest edges. Two slightly leaning stems, the way birches often grow
in clumps, carry a crown of a few overlapping lumps.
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
	rng = np.random.default_rng(11)
	# x points at the camera, so the spread is along y
	tris = trunk((0, 0, 0), (0.1, 0.7, 4.2), 0.13, 0.06, "bark")
	tris += trunk((-0.1, 0.1, 0), (-0.2, -0.8, 3.8), 0.1, 0.05, "bark")
	for c, r in (((0.1, 0.9, 4.4), 0.95), ((-0.2, -0.9, 4.0), 0.9), ((0.0, 0.0, 4.9), 0.85), ((0.4, 1.4, 3.7), 0.6), ((0.3, -0.2, 3.8), 0.6)):
		tris += blob(c, (r, r, r * 0.8), rng, 0.22, "leaves")
	return Mesh(tris=tris, lines=list(), yaw=0.0, roll=0.0, tone_steps=(0.3, 0.72), outline_step=0.15)
