extends RefCounted
## The light over the board under the night rule (context section 36, item
## 11): white by day, warming over the last 2 day rounds (dusk), a deep blue
## at night, and back through a pale dawn. Feed it to a CanvasModulate.

const DAY := Color(1, 1, 1)
const DUSK := Color(1.0, 0.78, 0.62)
const NIGHT := Color(0.34, 0.42, 0.68)
const DAWN := Color(0.86, 0.84, 0.98)


## The tint for round r of a game with these rules (white if no night rule).
static func tint(rules: RefCounted, r: int) -> Color:
	if rules.day_rounds <= 0 or rules.night_rounds <= 0:
		return DAY
	var f: int = (r - 1) % (rules.day_rounds + rules.night_rounds)
	if f >= rules.day_rounds:
		return NIGHT
	if f == 0 and r > 1:
		return DAWN
	var dark: int = rules.day_rounds - f  # rounds to dark, this one included
	if dark == 2:
		return DAY.lerp(DUSK, 0.5)
	if dark == 1:
		return DUSK
	return DAY
