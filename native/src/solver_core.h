// The value-iteration kernel of core/solver.gd in C++ (context section 34).
// A line-for-line port of Solver._solve and Solver._update: same queue order,
// arithmetic in double, values stored as float, so it gives the GDScript
// kernel's values. The move tables are built in GDScript and handed in.
#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>

#include <vector>

namespace godot {

class SolverCore : public RefCounted {
	GDCLASS(SolverCore, RefCounted)

	int nb = 0, nl = 0, nc = 1, ns = 1, bs = 0, ws = 0, cs = 0;
	double p = 0.0;
	std::vector<int> water, site, end_, spin, end_leg, spin_leg, pred_start, pred_list, site_block;
	std::vector<std::vector<float>> plain;  // per leg, once solved

	double update(int k, int leg, std::vector<float> &v, const std::vector<uint8_t> &excluded, std::vector<float> &a) const;
	std::vector<float> solve(int leg, const std::vector<uint8_t> &excluded, bool warm) const;

protected:
	static void _bind_methods();

public:
	void setup(int p_nb, int p_nl, int p_nc, int p_ns, double p_p, const PackedInt32Array &p_water, const PackedInt32Array &p_site, const PackedInt32Array &p_end, const PackedInt32Array &p_spin, const PackedInt32Array &p_end_leg, const PackedInt32Array &p_spin_leg, const PackedInt32Array &p_pred_start, const PackedInt32Array &p_pred_list);
	PackedFloat32Array solve_plain(int leg);
	PackedFloat32Array solve_excluding(int leg, const PackedByteArray &excluded);
};

}  // namespace godot
