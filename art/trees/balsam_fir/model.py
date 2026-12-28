'''A balsam fir, about 6.5 m: a neat, narrow spire.

Told apart from the red spruce by its shape: more tiers, a smooth hem and a
sharp tip, so it reads as tidy where the spruce reads as ragged.
'''
import numpy as np

from pixgen.raster_mesh import Mesh
from trees.parts import cone, trunk

TIERS = 8


def geometry(params: dict) -> Mesh:
	'''The tree, standing at the origin.

	Args:
		params: No axes yet.

	Returns:
		Mesh with its foot at the origin.
	'''
	rng = np.random.default_rng(4)
	tris = trunk((0, 0, 0), (0, 0, 1.0), 0.13, 0.1)
	for k in range(TIERS):
		f = k / (TIERS - 1)
		tris += cone(0.7 + 4.6 * f, 1.25 - 1.0 * f, 1.4 - 0.2 * f, rng, 0.06, 0.1, segments=12, phase=k * 0.5)
	tris += cone(5.6, 0.18, 1.0, rng, 0.0, 0.0, segments=6)	# the spire
	return Mesh(tris=tris, lines=list(), yaw=0.0, roll=0.0, tone_steps=(0.25, 0.7), outline_step=0.15)
