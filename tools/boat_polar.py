'''Polar sheet: the Mirror at every heading round a circle, wind from the top, spinnaker up where it flies.

Usage: uv run python tools/boat_polar.py out.png (after building the art)
'''
import json, math, sys
from PIL import Image, ImageDraw
A = 'assets/boat/mudskipper/'
m = json.load(open(A + 'asset.json'))
def rect(state: str, **ax: float) -> list:
	idx = 0
	for k, vals in m['states'][state]['axes'].items():
		idx = idx * len(vals) + vals.index(ax[k])
	return m['states'][state]['frames'][idx]
Z, R = 3, 330
out = Image.new('RGBA', (2 * 900, 900), (40, 90, 120, 255))
d = ImageDraw.Draw(out)
for k, variant in enumerate(('mudskipper', 'classic')):
	sheet = Image.open(A + variant + '.png')
	cx, cy = 450 + 900 * k, 470
	d.line((cx, 20, cx, 90), fill='white', width=4)
	d.polygon(((cx, 100), (cx - 10, 80), (cx + 10, 80)), fill='white')
	d.text((cx + 14, 30), 'wind', fill='white')
	for i in range(16):
		h = i * 22.5
		a = (h + 180) % 360 - 180 if h != 180 else 180.0
		st, ax = ('spin', dict(heading=h, wind=a, fill=1.0)) if abs(a) >= 112.5 else ('sail', dict(heading=h, wind=a, luff=0))
		x, y, w, hh = rect(st, **ax)
		f = sheet.crop((x, y, x + w, y + hh)).resize((w * Z, hh * Z), Image.NEAREST)
		px, py = cx + R * math.sin(math.radians(h)), cy - R * math.cos(math.radians(h))
		out.alpha_composite(f, (int(px - 32 * Z), int(py - 50 * Z + 20)))
		d.text((px - 12, py + 30), f'{a:g}', fill='white')
out.save(sys.argv[1])
