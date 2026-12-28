#include "solver_core.h"

#include <godot_cpp/core/class_db.hpp>

#include <algorithm>
#include <cmath>

using namespace godot;

static constexpr double BIG = 1000.0;  // as Solver.BIG
static constexpr double EPS = 0.01;  // as Solver.EPS

static int off_wind(int heading, int wind) {
	int off = std::abs(heading - wind) % 8;
	return std::min(off, 8 - off);
}

static std::vector<int> to_vec(const PackedInt32Array &a) {
	return std::vector<int>(a.ptr(), a.ptr() + a.size());
}

void SolverCore::setup(int p_nb, int p_nl, int p_nc, int p_ns, double p_p, const PackedInt32Array &p_water, const PackedInt32Array &p_site, const PackedInt32Array &p_end, const PackedInt32Array &p_spin, const PackedInt32Array &p_end_leg, const PackedInt32Array &p_spin_leg, const PackedInt32Array &p_pred_start, const PackedInt32Array &p_pred_list) {
	nb = p_nb;
	nl = p_nl;
	nc = p_nc;
	ns = p_ns;
	p = p_p;
	cs = ns * 2;
	ws = nc * cs;
	bs = 8 * ws;
	water = to_vec(p_water);
	site = to_vec(p_site);
	end_ = to_vec(p_end);
	spin = to_vec(p_spin);
	end_leg = to_vec(p_end_leg);
	spin_leg = to_vec(p_spin_leg);
	pred_start = to_vec(p_pred_start);
	pred_list = to_vec(p_pred_list);
	site_block.clear();
	for (int k = 0; k < nb; k++) {
		if (site[k] >= 0) {
			if ((int)site_block.size() <= site[k]) {
				site_block.resize(site[k] + 1, -1);
			}
			site_block[site[k]] = k;
		}
	}
	plain.assign(nl, {});
}

// Solver._update: one Bellman update of every state at block k.
double SolverCore::update(int k, int leg, std::vector<float> &v, const std::vector<uint8_t> &excluded, std::vector<float> &a) const {
	const double q = 1.0 - p, q2 = q * q, pq2 = 2.0 * p * q, p2 = p * p;
	const int top = nc - 1, smax = ns - 1;
	std::fill(a.begin(), a.end(), (float)BIG);
	for (int w2 = 0; w2 < 8; w2++) {
		const int wn = (w2 + 1) % 8, wn2 = (w2 + 2) % 8;
		bool any = false;
		for (int h = 0; h < 8; h++) {
			const int off = off_wind(h, w2);
			if (off == 0) {
				continue;
			}
			const int j = (w2 * nb + k) * 8 + h;
			for (int kind = 0; kind < 2; kind++) {
				const int e = kind == 0 ? end_[j] : spin[j];
				if (e < 0) {
					continue;
				}
				any = true;
				const int leg2 = (kind == 0 ? end_leg : spin_leg)[j * nl + leg];
				for (int s = 0; s < ns; s++) {
					for (int u = 0; u < 2; u++) {
						int s2 = s, u2 = 0;
						if (kind == 0) {
							if (off >= 3 && u == 1) {
								continue;
							}
						} else {
							if (u == 1) {
								s2 = s;
							} else if (s > 0) {
								s2 = s - 1;
							} else {
								continue;
							}
							u2 = 1;
						}
						const int slot = w2 * ws + s * 2 + u;
						if (leg2 == nl) {
							for (int c = 0; c < nc; c++) {
								a[slot + c * cs] = std::min(a[slot + c * cs], 1.0f);
							}
							continue;
						}
						const float *vl = leg2 == leg ? v.data() : plain[leg2].data();
						const int base = e * bs + s2 * 2 + u2;
						const int st = site[e];
						const bool camp = st >= 0 && !(leg2 == leg && !excluded.empty() && excluded[st]);
						double cards = BIG;
						if (camp) {
							const int cb = e * bs + top * cs + s2 * 2;
							cards = 2.0 + q2 * vl[cb + w2 * ws] + pq2 * vl[cb + wn * ws] + p2 * vl[cb + wn2 * ws];
						}
						for (int c = 0; c < nc; c++) {
							const int t = base + c * cs;
							double val = 1.0 + q * vl[t + w2 * ws] + p * vl[t + wn * ws];
							if (camp) {
								val = std::min(val, cards);
								if (s2 < smax) {
									const int sb = e * bs + c * cs + (s2 + 1) * 2;
									val = std::min(val, 2.0 + q2 * vl[sb + w2 * ws] + pq2 * vl[sb + wn * ws] + p2 * vl[sb + wn2 * ws]);
								}
							}
							if (val < a[slot + c * cs]) {
								a[slot + c * cs] = (float)val;
							}
						}
					}
				}
			}
		}
		if (!any) {
			for (int c = 0; c < nc; c++) {
				for (int s = 0; s < ns; s++) {
					for (int u = 0; u < 2; u++) {
						const int t = k * bs + c * cs + s * 2 + u;
						a[w2 * ws + c * cs + s * 2 + u] = (float)(1.0 + q * v[t + w2 * ws] + p * v[t + wn * ws]);
					}
				}
			}
		}
	}
	double change = 0.0;
	const int kb = k * bs;
	for (int w = 0; w < 8; w++) {
		for (int c = 0; c < nc; c++) {
			for (int su = 0; su < cs; su++) {
				double best = BIG;
				for (int n = 0; n <= c; n++) {
					best = std::min(best, (double)a[((w + n) % 8) * ws + (c - n) * cs + su]);
				}
				const int at = kb + w * ws + c * cs + su;
				change = std::max(change, std::abs((double)v[at] - best));
				v[at] = (float)best;
			}
		}
	}
	return change;
}

// Solver._solve: asynchronous value iteration over a queue of blocks.
std::vector<float> SolverCore::solve(int leg, const std::vector<uint8_t> &excluded, bool warm) const {
	std::vector<float> v;
	std::vector<int> queue;
	std::vector<uint8_t> queued(nb, 0);
	if (!warm) {
		v.assign((size_t)nb * bs, (float)BIG);
		for (int k : water) {
			queue.push_back(k);
			queued[k] = 1;
		}
	} else {
		v = plain[leg];
		for (size_t s = 0; s < excluded.size(); s++) {
			if (excluded[s]) {
				const int at = site_block[s];
				for (int i = pred_start[at]; i < pred_start[at + 1]; i++) {
					const int j = pred_list[i];
					if (!queued[j]) {
						queue.push_back(j);
						queued[j] = 1;
					}
				}
			}
		}
	}
	std::vector<float> a(bs);
	size_t head = 0;
	while (head < queue.size()) {
		const int k = queue[head++];
		queued[k] = 0;
		if (update(k, leg, v, excluded, a) > EPS) {
			for (int i = pred_start[k]; i < pred_start[k + 1]; i++) {
				const int j = pred_list[i];
				if (!queued[j]) {
					queue.push_back(j);
					queued[j] = 1;
				}
			}
		}
		if (head > 4096 && head * 2 > queue.size()) {
			queue.erase(queue.begin(), queue.begin() + head);
			head = 0;
		}
	}
	return v;
}

static PackedFloat32Array to_packed(const std::vector<float> &v) {
	PackedFloat32Array out;
	out.resize(v.size());
	std::copy(v.begin(), v.end(), out.ptrw());
	return out;
}

PackedFloat32Array SolverCore::solve_plain(int leg) {
	plain[leg] = solve(leg, {}, false);
	return to_packed(plain[leg]);
}

PackedFloat32Array SolverCore::solve_excluding(int leg, const PackedByteArray &excluded) {
	return to_packed(solve(leg, std::vector<uint8_t>(excluded.ptr(), excluded.ptr() + excluded.size()), true));
}

void SolverCore::_bind_methods() {
	ClassDB::bind_method(D_METHOD("setup", "nb", "nl", "nc", "ns", "p", "water", "site", "end", "spin", "end_leg", "spin_leg", "pred_start", "pred_list"), &SolverCore::setup);
	ClassDB::bind_method(D_METHOD("solve_plain", "leg"), &SolverCore::solve_plain);
	ClassDB::bind_method(D_METHOD("solve_excluding", "leg", "excluded"), &SolverCore::solve_excluding);
}
