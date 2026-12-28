// The value-iteration kernel of core/night_solver.gd in C++ (context sections
// 34, 35 and 39 E). A line-for-line port of NightSolver._solve_night and
// _update_night: same sweep order, arithmetic in double, values stored as
// float, so it gives the GDScript kernel's values exactly (on any number of
// threads).
#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>

#include <vector>

namespace godot {

class NightCore : public RefCounted {
	GDCLASS(NightCore, RefCounted)

	int nb = 0, nl = 0, nc = 1, ns = 1, C = 1, D = 0, dusk = 0, cmax = 0, nsites = 0;
	int cs = 0, ws = 0, ps = 0, bs = 0, csz = 0;
	double p = 0.0;
	std::vector<std::vector<double>> binom;
	std::vector<int> rests, water, site, end_, spin, end_leg, spin_leg, end1, end1_leg, pred_start, pred_list, site_block;
	std::vector<std::vector<int>> readers;  // per phase: the phases that read it
	std::vector<std::vector<float>> plain, plain_c;  // per leg, once solved

	int vi(int k, int f, int w, int c, int s, int u) const { return k * bs + f * ps + (w % 8) * ws + c * cs + s * 2 + u; }
	int ci(int st, int f, int pts, int w, int c, int s) const { return st * csz + ((f * (cmax + 1) + pts) * 8 + (w % 8)) * nc * ns + c * ns + s; }
	double camp_next(const float *vl, const float *cvl, int st, int k, int f, int pts, int w, int c, int s) const;
	double trade_spin(const float *vl, int k, int f, int pts, int w, int c, int s) const;
	double update(int k, int f, int leg, std::vector<float> &v, std::vector<float> &cv, const std::vector<uint8_t> &excluded, std::vector<float> &a) const;
	void solve(int leg, const std::vector<uint8_t> &excluded, bool warm, std::vector<float> &v, std::vector<float> &cv) const;

protected:
	static void _bind_methods();

public:
	void setup(const PackedInt32Array &dims, double p_p, const PackedInt32Array &p_rests, const PackedInt32Array &p_water, const PackedInt32Array &p_site, const PackedInt32Array &p_end, const PackedInt32Array &p_spin, const PackedInt32Array &p_end_leg, const PackedInt32Array &p_spin_leg, const PackedInt32Array &p_end1, const PackedInt32Array &p_end1_leg, const PackedInt32Array &p_pred_start, const PackedInt32Array &p_pred_list);
	Array solve_plain(int leg);
	Array solve_excluding(int leg, const PackedByteArray &excluded);
};

}  // namespace godot
