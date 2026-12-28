extends RefCounted
## Fairness and finishability check: how many turns the whole course takes
## under a fixed wind, by breadth-first search over (block, gates passed).

const Rules := preload("res://core/rules.gd")


## Fewest turns from the start blocks across every gate in order, with the
## wind held fixed and no other boats, cards or spinnakers. -1 if impossible.
static func fewest_turns(board: RefCounted, wind: int) -> int:
	var w: int = board.width
	var h: int = board.height
	var stages: int = board.gates.size()
	var seen := PackedByteArray()
	seen.resize(w * h * stages)
	var frontier: Array[Vector3i] = []  # x, y, gates passed
	for b: Vector2i in board.start_blocks:
		frontier.append(Vector3i(b.x, b.y, 0))
		seen[b.y * w + b.x] = 1
	var turns := 0
	while not frontier.is_empty():
		turns += 1
		var next: Array[Vector3i] = []
		for s in frontier:
			var p := Vector2i(s.x, s.y)
			for heading in 8:
				var steps := Rules.path(board, p, heading, wind)
				if steps.is_empty():
					continue
				var q: Vector2i = steps[-1]
				var stage := s.z
				# crossing the last gate back the wrong way undoes it, so dipping
				# past a mark and straight back does not count as rounding it
				if stage > 0:
					var g: PackedVector2Array = board.gates[stage - 1]
					if Rules.crosses(PackedVector2Array([g[1], g[0]]), Vector2(p), Vector2(q)):
						stage -= 1
				while stage < stages and Rules.crosses(board.gates[stage], Vector2(p), Vector2(q)):
					stage += 1
				if stage == stages:
					return turns
				var k := (stage * h + q.y) * w + q.x
				if seen[k] == 0:
					seen[k] = 1
					next.append(Vector3i(q.x, q.y, stage))
		frontier = next
	return -1


## fewest_turns() under each of the 8 winds, indexed like Rules.DIRS.
static func turns_by_wind(board: RefCounted) -> Array[int]:
	var out: Array[int] = []
	for wind in 8:
		out.append(fewest_turns(board, wind))
	return out
