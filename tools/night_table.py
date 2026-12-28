'''Summarises night-rule rollout metrics files (tools/rollout.gd --out) against
the targets in context section 26, one row per file.

Usage: uv run python tools/night_table.py runs/night/*.json
'''
import json
import statistics as st
import sys

if __name__ == "__main__":
	print("| Run | Last finish (median, sd/mean) | Margin / last | Winner's gap <= 1 | Camps/boat | Never camp | Nights at sea | Points/camp | Spinnaker share of points | Wind cards | Seat wins |")
	print("| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |")
	for path in sys.argv[1:]:
		d = json.load(open(path))
		games = d["games"]
		last, margin, close = [], [], 0
		camps, never, sea, pts, spins, wind = [], 0, [], 0, 0, []
		seat = {}
		for g in games:
			fr = sorted(b["finish_round"] for b in g["boats"] if b["place"] > 0)
			if len(fr) == len(g["boats"]):
				last.append(fr[-1])
				margin.append((fr[-1] - fr[0]) / fr[-1])
			if len(fr) > 1 and fr[1] - fr[0] <= 1:
				close += 1
			for b in g["boats"]:
				s = b["stats"]
				camps.append(s["camps"])
				never += s["camps"] == 0
				sea.append(s["nights_at_sea"])
				pts += s.get("points", 0)
				spins += s.get("spins_traded", 0)
				wind.append(s["wind_spent"])
				if b["place"] == 1:
					seat[b["seat"]] = seat.get(b["seat"], 0) + 1
		n = len(camps)
		name = path.split("/")[-1].removesuffix(".json")
		wins = "/".join(str(seat.get(k, 0)) for k in sorted(set(seat) | {1, 2, 3, 4}))
		print(f"| {name} | {st.median(last):.0f}, {st.pstdev(last) / st.mean(last):.0%} | {st.median(margin):.0%} | {close / len(games):.0%} | {st.mean(camps):.2f} | {never / n:.0%} | {st.mean(sea):.2f} | {pts / max(1, sum(camps)):.2f} | {2 * spins / max(1, pts):.0%} | {st.mean(wind):.1f} | {wins} |")
