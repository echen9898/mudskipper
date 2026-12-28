'''R/V Mudskipper, a parametric Mirror dinghy.

Object frame: x forward, y to port, z up, metres, waterline at z=0.
Ported from Eric's mirror.py. The gunwale rail and the rudder are their own
parts, so the Mudskipper palette can colour them differently from the
classic one.
'''
from collections.abc import Callable

import numpy as np

from pixgen.raster_mesh import Mesh


def lerp(x: float, xs: tuple, ys: tuple) -> float:
	'''Piecewise-linear interpolation.'''
	return np.interp(x, xs, ys)


XS = (-1.65, -0.9, -0.1, 0.8, 1.65)	# stations along the hull, stern to bow


def gun(x: float) -> float: return lerp(x, XS, (0.56, 0.67, 0.695, 0.60, 0.34))	# half-beam at the gunwale
def sheer(x: float) -> float: return lerp(x, XS, (0.42, 0.39, 0.40, 0.47, 0.60))	# gunwale height
def chine(x: float) -> float: return gun(x) * lerp(x, XS, (0.86, 0.88, 0.88, 0.84, 0.80))
def chz(x: float) -> float: return lerp(x, XS, (0.10, 0.02, -0.02, 0.05, 0.30))	# chine height
def keel(x: float) -> float: return lerp(x, XS, (0.02, -0.12, -0.16, -0.08, 0.22))


def hull() -> list[tuple]:
	'''Hull triangles: topsides, bottom, gunwale rail, inside, seats, transoms, bulkheads.'''
	tris = list()
	def quad(a: tuple, b: tuple, c: tuple, d: tuple, mat: str) -> None:
		tris.append((a, b, c, mat)); tris.append((a, c, d, mat))
	st = np.linspace(-1.65, 1.65, 23)
	for x0, x1 in zip(st[:-1], st[1:]):
		xm = (x0 + x1) / 2
		for s in (1, -1):
			p = lambda f, z, x, k=1.0: (x, s * f(x) * k, z(x))
			quad(p(gun, sheer, x0), p(gun, sheer, x1), p(chine, chz, x1), p(chine, chz, x0), "hull")
			quad(p(chine, chz, x0), p(chine, chz, x1), (x1, 0, keel(x1)), (x0, 0, keel(x0)), "bottom")
			# gunwale rail, then the inside of the topsides
			r = lambda x: gun(x) - 0.07
			quad(p(gun, sheer, x0), p(gun, sheer, x1), p(r, sheer, x1), p(r, sheer, x0), "rail")
			if xm > 0.55 or xm < -1.3:
				dz = lambda x: sheer(x) - 0.03
				quad(p(r, dz, x0), p(r, dz, x1), (x1, 0, dz(x1) + 0.03), (x0, 0, dz(x0) + 0.03), "wood")
			else:
				seat = lambda x: gun(x) - 0.30
				sz = lambda x: 0.24
				fl = lambda x: 0.0
				quad(p(r, sheer, x0), p(r, sheer, x1), p(r, sz, x1), p(r, sz, x0), "inside")
				quad(p(r, sz, x0), p(r, sz, x1), p(seat, sz, x1), p(seat, sz, x0), "wood")
				quad(p(seat, sz, x0), p(seat, sz, x1), p(seat, fl, x1), p(seat, fl, x0), "inside")
				quad(p(seat, fl, x0), p(seat, fl, x1), (x1, 0, 0), (x0, 0, 0), "inside")
	for x in (-1.65, 1.65):	# transoms: the flat pram bow is what says Mirror
		g, c = gun(x), chine(x)
		quad((x, g, sheer(x)), (x, -g, sheer(x)), (x, -c, chz(x)), (x, c, chz(x)), "hull")
		tris.append(((x, c, chz(x)), (x, -c, chz(x)), (x, 0, keel(x)), "hull"))
	for x in (0.55, -1.3):	# bulkheads
		quad((x, .55, sheer(x) - .03), (x, -.55, sheer(x) - .03), (x, -.5, 0), (x, .5, 0), "inside")
	quad((-.18, .42, .3), (-.18, -.42, .3), (.04, -.42, .3), (.04, .42, .3), "wood")
	return tris


MAST = np.array([0.62, 0, 0.45])
HEAD = np.array([0.55, 0, 3.0])


def sails(boom: float, jib: float, side: int, flap: bool, phase: float = 0.0, jib_up: bool = True) -> tuple[list[tuple], list[tuple]]:
	'''Cambered sail grids, plus spars as lines. side is +1 when the sails set to port.

	phase (radians) moves the flapping wave along the sail, for luff loops;
	jib_up False drops the jib (it comes down while the spinnaker flies).
	'''
	tris, lines = list(), list()
	n = 14
	def swing(r: float, z: float, ang: float) -> np.ndarray:	# point r metres aft of the mast at height z
		return np.array([0.60 - 0.02 * z - r * np.cos(ang), side * r * np.sin(ang), z])
	def grid(f: Callable[[float, float], np.ndarray], mat: str) -> None:
		g = list(list(f(i / n, j / n) for j in range(n + 1)) for i in range(n + 1))
		for i in range(n):
			for j in range(n):
				a, b, c, d = g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]
				tris.append((a, b, c, mat)); tris.append((a, c, d, mat))
	def main(u: float, v: float) -> np.ndarray:	# u along the chord, v up the luff
		z = 0.92 + 3.95 * v
		chord = 2.05 * (1 - v) + 0.32 * np.sin(np.pi * v)
		ang = boom + np.radians(9) * v
		p = swing(chord * u, z + 0.10 * u * (1 - v), ang)
		belly = 0.13 * chord * np.sin(np.pi * u ** 0.8)
		if flap:
			belly = 0.12 * chord * np.sin(2 * np.pi * u + 2 * v + phase)
		return p + belly * np.array([np.sin(ang), side * np.cos(ang), 0])
	grid(main, "sail")
	for v in (0.27, 0.55):	# sail seams, one pixel wide
		for i in range(8):
			lines.append((main(i / 8, v), main((i + 1) / 8, v), "sail", 0))
	tack, head = np.array([1.60, 0, .62]), np.array([.60, 0, 2.95])
	clew = np.array([1.60 - 1.45 * np.cos(jib), side * 1.45 * np.sin(jib), 0.85])
	if boom > np.radians(80):	# goosewinged: jib set on the other side
		clew[1] *= -1
	def jibf(u: float, v: float) -> np.ndarray:
		luff = tack + (head - tack) * v
		leech = clew + (head - clew) * v
		p = luff + (leech - luff) * u
		s = np.sign(clew[1]) if abs(clew[1]) > .01 else side
		amp = 0.16 * (1 - v) * (np.sin(np.pi * u) if not flap else np.sin(2 * np.pi * u + 3 * v + phase))
		return p + np.array([0.3, s, 0]) * amp
	if jib_up:
		grid(jibf, "jib")
	lines.append((MAST, HEAD, "spar", 2))
	lines.append((np.array([.57, 0, 2.0]), swing(0, 4.95, 0), "spar", 2))	# gunter yard
	lines.append((swing(0, .88, 0), swing(2.1, .98, boom), "spar", 2))	# boom
	lines.append((np.array([-1.72, 0, .45]), np.array([-1.0, side * -.12, .52]), "spar", 3))	# tiller
	lines.append((np.array([-1.72, 0, .5]), np.array([-1.80, 0, -.05]), "rudder", 1))
	return tris, lines


def spinnaker(off: float, fill: float, windward: int, phase: float | None = None) -> tuple[list[tuple], list[tuple]]:
	'''A symmetric spinnaker ballooning ahead of the boat from the masthead, and its pole.

	Args:
		off: Angle off the wind in degrees, 112.5 (broad reach) to 180 (run).
		fill: 0..1 through the hoist: the head climbs the mast, the sail
			spreads and fills last, so it is narrow while it goes up
			(manual section 11).
		windward: +1 if the pole is set to port.
		phase: None when drawing; else blanketed, radians through the luff
			loop: the luff curls in and the belly collapses and refills.

	Returns:
		Triangles and lines, in the boat frame.
	'''
	tris, lines = list(), list()
	n = 14
	a = abs(off)
	pole = np.radians(np.interp(a, (112.5, 135, 180), (30, 45, 75)))	# pole angle off the bow
	sheet = np.radians(np.interp(a, (112.5, 135, 180), (18, 35, 75))) * fill	# clew angle to leeward
	foot = np.array([0.62, 0, 1.0])
	tack = foot + np.array([1.5 * np.cos(pole), windward * 1.5 * np.sin(pole), 0.1])
	clew = foot + np.array([1.6 * np.cos(sheet), -windward * 1.6 * np.sin(sheet), 0.0 + 0.4 * (1 - fill)])
	# tied at the top of the rig: the gunter yard's peak, the mainsail's head
	# (HEAD is only the lower mast's top, where the jib is hoisted)
	peak = np.array([0.50, 0, 4.85])
	head = MAST + (peak - MAST) * (0.2 + 0.8 * min(fill / 0.75, 1.0)) + np.array([0.08, 0, 0])
	amp = 1.5 * fill ** 1.5
	if phase is not None:
		amp *= 0.55 + 0.25 * np.sin(phase)
	def f(u: float, v: float) -> np.ndarray:	# u luff to leech, v foot to head
		luff, leech = tack + (head - tack) * v, clew + (head - clew) * v
		profile = (1 - v) ** 0.35 * (0.6 + 0.4 * np.sin(np.pi * v))	# broad shoulders, closing at the head
		across = np.sin(np.pi * u) ** 0.6
		if phase is not None:	# the luff curls in, a wave running up it
			across -= 0.6 * max(0.0, 1 - u / 0.35) * (0.5 + 0.5 * np.sin(phase + 5 * v))
		# the edges bow out sideways (luff to windward, leech to leeward), so
		# the sail reads as a balloon from behind as well as from the side
		bow = 0.55 * fill * np.sin(np.pi * v) ** 0.6 * (1 - 2 * u)
		return luff + (leech - luff) * u + amp * profile * across * np.array([1.0, 0.15 * windward, 0.25]) + np.array([0, windward * bow, 0])
	g = list(list(f(i / n, j / n) for j in range(n + 1)) for i in range(n + 1))
	for i in range(n):
		for j in range(n):
			p, q, r, t = g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]
			tris.append((p, q, r, "spinnaker")); tris.append((p, r, t, "spinnaker"))
	lines.append((foot, tack, "spar", 2))
	return tris, lines


def stowed(hoist: float, tent: bool) -> tuple[list[tuple], list[tuple]]:
	'''Sails down or going up or down, with the boom central (context section 31).

	Args:
		hoist: 0 main lowered onto the boom and jib rolled, 1 both up and
			slack; in between the in-between frame as they rise or drop.
		tent: A boom tent over the boom down to the gunwales (camped).

	Returns:
		Triangles and lines, in the boat frame.
	'''
	tris, lines = list(), list()
	def quad(a: tuple, b: tuple, c: tuple, d: tuple, mat: str) -> None:
		tris.append((a, b, c, mat)); tris.append((a, c, d, mat))
	def boom_z(x: float) -> float: return lerp(x, (-1.52, 0.58), (0.98, 0.88))
	tack, head = np.array([1.60, 0, .62]), np.array([.60, 0, 2.95])
	if hoist > 0:
		n = 10
		def main(u: float, v: float) -> np.ndarray:	# slack, a shallow ripple
			z = 0.92 + 3.95 * v * hoist
			chord = 2.05 * (1 - v) + 0.32 * np.sin(np.pi * v)
			return np.array([0.60 - 0.02 * z - chord * u, 0.06 * chord * np.sin(2 * np.pi * u + 2 * v), z])
		clew = np.array([1.60 - 1.45 * np.cos(0.1), 1.45 * np.sin(0.1), 0.85])
		def jibf(u: float, v: float) -> np.ndarray:	# half rolled: the clew winds in towards the stay
			u *= hoist
			luff, leech = tack + (head - tack) * v, clew + (head - clew) * v
			return luff + (leech - luff) * u
		for f, mat in ((main, "sail"), (jibf, "jib")):
			g = list(list(f(i / n, j / n) for j in range(n + 1)) for i in range(n + 1))
			for i in range(n):
				for j in range(n):
					quad(g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1], mat)
	else:
		lines.append((tack, head, "jib", 2))	# rolled round the forestay
		if not tent:	# the main flaked on the boom: a thin bundle
			st = np.linspace(0.5, -1.45, 8)
			for x0, x1 in zip(st[:-1], st[1:]):
				for s in (1, -1):
					quad((x0, 0, boom_z(x0) + .14), (x1, 0, boom_z(x1) + .14), (x1, s * .09, boom_z(x1) + .03), (x0, s * .09, boom_z(x0) + .03), "sail")
	if tent:	# ridge just over the boom, skirts to just outside the gunwales
		st = np.linspace(0.45, -1.45, 10)
		ridge = lambda x: (x, 0, boom_z(x) + .06)
		edge = lambda x, s: (x, s * (gun(x) + .03), sheer(x) + .02)
		for x0, x1 in zip(st[:-1], st[1:]):
			for s in (1, -1):
				quad(ridge(x0), ridge(x1), edge(x1, s), edge(x0, s), "tent")
		for x in (st[0], st[-1]):
			tris.append((ridge(x), edge(x, 1), edge(x, -1), "tent"))
	# the gunter yard rises from along the boom to near upright
	yard = (np.array([.55, 0, .98]), np.array([-1.35, 0, 1.02])), (np.array([.57, 0, 2.0]), np.array([.50, 0, 4.95]))
	lines.append((*(lo + (hi - lo) * hoist for lo, hi in zip(*yard)), "spar", 2))
	lines.append((MAST, HEAD, "spar", 2))
	lines.append((np.array([.58, 0, .88]), np.array([-1.52, 0, .98]), "spar", 2))	# boom
	lines.append((np.array([-1.72, 0, .45]), np.array([-1.0, 0, .52]), "spar", 3))	# tiller
	lines.append((np.array([-1.72, 0, .5]), np.array([-1.80, 0, -.05]), "rudder", 1))
	return tris, lines


def pose(theta: float) -> tuple[float, float, float]:
	'''Boom angle, jib angle and heel, in radians, for an angle off the wind in degrees.'''
	a = abs(theta)
	boom = np.interp(a, (0, 30, 45, 67.5, 90, 112.5, 135, 157.5, 180), (2, 5, 11, 24, 40, 55, 68, 79, 85))
	heel = np.interp(a, (0, 30, 45, 67.5, 90, 112.5, 135, 180), (0, 3, 15, 15, 12, 8, 5, 0))
	jib = np.interp(a, (0, 45, 90, 135, 180), (8, 17, 38, 55, 62))
	return np.radians(boom), np.radians(jib), np.radians(heel)


MESH = dict(tone_steps=(0.36, 0.72), outline_step=0.35, soft_parts=dict(sail=(0.40, 0.5), jib=(0.40, 0.5), spinnaker=(0.25, 0.8)), waterline_parts=set(("hull", "bottom")))


LUFF = 3	# frames in a luff loop


def geometry(params: dict) -> Mesh:
	'''The boat for one frame of any state.

	Args:
		params: one state's axes. Every state has "heading" (degrees
			clockwise from up the screen). sail: "wind", the angle off the
			wind, positive when it comes over the port bow (sails to
			starboard), +-180 a run with the boom to starboard or port; and
			"luff", 0 drawing, else 1..LUFF through the flapping loop of a
			blanketed boat (head to wind flaps at any luff). spin: "wind"
			and "fill" (the hoist). spinluff: "wind" and "luff", the
			spinnaker and main flapping. moored: "hoist", 0 sails down to 1
			up; camp: "tent", sails down under a boom tent. gybe: "boom", degrees, positive to
			starboard, and "spin". The jib is down while the spinnaker flies.

	Returns:
		The mesh, posed and heeled.
	'''
	yaw = np.radians(params["heading"])
	if "hoist" in params or "tent" in params:	# moored or camped: upright
		st, lines = stowed(params.get("hoist", 0.0), bool(params.get("tent", 0)))
		return Mesh(tris=hull() + st, lines=lines, yaw=yaw, roll=0.0, **MESH)
	if "boom" in params:	# mid-gybe: boom crossing at a run, boat upright
		lee = -1 if params["boom"] >= 0 else 1
		st, lines = sails(np.radians(abs(params["boom"])), np.radians(45), lee, False, jib_up=not params["spin"])
		if params["spin"]:
			t, l = spinnaker(180, 1.0, -lee)
			st, lines = st + t, lines + l
		return Mesh(tris=hull() + st, lines=lines, yaw=yaw, roll=0.0, **MESH)
	off = params["wind"]
	boom, jib, heel = pose(off)
	lee = -1 if off >= 0 else 1	# wind on port sets the sails to starboard
	luff = int(params.get("luff", 0))
	phase = 2 * np.pi * (luff - 1) / LUFF if luff else 0.0
	spin = "fill" in params or "spin" in params
	st, lines = sails(boom, jib, lee, abs(off) < 35 or luff > 0, phase, jib_up=not spin)
	if luff:
		heel *= 0.3
	if spin:
		t, l = spinnaker(off, params.get("fill", 1.0), -lee, phase if luff else None)
		st, lines = st + t, lines + l
	return Mesh(tris=hull() + st, lines=lines, yaw=yaw, roll=-lee * heel, **MESH)
