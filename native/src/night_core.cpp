#include "night_core.h"

#include <godot_cpp/core/class_db.hpp>

#include <algorithm>
#include <atomic>
#include <cmath>
#include <thread>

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

// GDScript's minf: (a < b) ? a : b
static inline double minf(double a, double b) {
	return a < b ? a : b;
}

static double choose(int n, int k) {
	double r = 1.0;
	for (int i = 0; i < k; i++) {
		r = r * (n - i) / (i + 1);
	}
	return r;
}

void NightCore::setup(const PackedInt32Array &dims, double p_p, const PackedInt32Array &p_rests, const PackedInt32Array &p_water, const PackedInt32Array &p_site, const PackedInt32Array &p_end, const PackedInt32Array &p_spin, const PackedInt32Array &p_end_leg, const PackedInt32Array &p_spin_leg, const PackedInt32Array &p_end1, const PackedInt32Array &p_end1_leg, const PackedInt32Array &p_pred_start, const PackedInt32Array &p_pred_list) {
	nb = dims[0];
	nl = dims[1];
	nc = dims[2];
	ns = dims[3];
	C = dims[4];
	D = dims[5];
	dusk = dims[6];
	cmax = dims[7];
	nsites = dims[8];
	p = p_p;
	cs = ns * 2;
	ws = nc * cs;
	ps = 8 * ws;
	bs = C * ps;
	csz = C * (cmax + 1) * 8 * nc * ns;
	rests = to_vec(p_rests);
	int every = 1;
	for (int r : rests) {
		every = std::max(every, r + 1);
	}
	binom.clear();
	// as NightSolver._build: rows 0..night_move_every + 1; only rows up to
	// 1 + the largest rest are read, so night_move_every is that + 1 at most
	for (int m = 0; m < every + 2; m++) {
		std::vector<double> row;
		for (int j = 0; j <= m; j++) {
			row.push_back(choose(m, j) * std::pow(p, j) * std::pow(1.0 - p, m - j));
		}
		binom.push_back(row);
	}
	water = to_vec(p_water);
	site = to_vec(p_site);
	end_ = to_vec(p_end);
	spin = to_vec(p_spin);
	end_leg = to_vec(p_end_leg);
	spin_leg = to_vec(p_spin_leg);
	end1 = to_vec(p_end1);
	end1_leg = to_vec(p_end1_leg);
	pred_start = to_vec(p_pred_start);
	pred_list = to_vec(p_pred_list);
	site_block.assign(nsites, -1);
	for (int k = 0; k < nb; k++) {
		if (site[k] >= 0 && site[k] < nsites) {
			site_block[site[k]] = k;
		}
	}
	// readers[f]: the phases whose values read phase f's: the one before, and
	// night phases whose reefed move and rests end in f
	readers.assign(C, {});
	for (int g = 0; g < C; g++) {
		readers[(g + 1) % C].push_back(g);
		const int gm = (g + 1 + rests[g]) % C;
		if (g >= D && gm != (g + 1) % C) {
			readers[gm].push_back(g);
		}
	}
	plain.assign(nl, {});
	plain_c.assign(nl, {});
}

double NightCore::trade_spin(const float *vl, int k, int f, int pts, int w, int c, int s) const {
	const int t = std::min(pts / 2, ns - 1 - s);
	return vl[vi(k, f, w, std::min(c + pts - 2 * t, nc - 1), s + t, 0)];
}

double NightCore::camp_next(const float *vl, const float *cvl, int st, int k, int f, int pts, int w, int c, int s) const {
	if (f != 0) {
		return cvl[ci(st, f, pts, w, c, s)];
	}
	return minf(vl[vi(k, 0, w, std::min(c + pts, nc - 1), s, 0)], trade_spin(vl, k, 0, pts, w, c, s));
}

// NightSolver._update_night: the sailing states of block k in phase f, then
// the camp states of the site there in phase f. Reads only other phases' values
// (and block k's own sailing values in phase f, for the camp), so the blocks of
// one phase may be updated in any order, or at once.
double NightCore::update(int k, int f, int leg, std::vector<float> &v, std::vector<float> &cv, const std::vector<uint8_t> &excluded, std::vector<float> &a) const {
	double change = 0.0;
	{
		const bool night = f >= D;
		const int f1 = (f + 1) % C;
		const bool day_next = f1 < D;
		const int m = 1 + rests[f];
		const int fm = (f + m) % C;
		const bool dusk_ok = night || f >= D - dusk;
		std::fill(a.begin(), a.end(), (float)BIG);
		for (int w2 = 0; w2 < 8; w2++) {
			bool any = false;
			for (int h = 0; h < 8; h++) {
				const int off = off_wind(h, w2);
				if (off == 0) {
					continue;
				}
				const int j = (w2 * nb + k) * 8 + h;
				for (int kind = 0; kind < (night ? 1 : 2); kind++) {
					const int e = night ? end1[j] : (kind == 0 ? end_[j] : spin[j]);
					if (e < 0) {
						continue;
					}
					any = true;
					const int leg2 = night ? end1_leg[j * nl + leg] : (kind == 0 ? end_leg : spin_leg)[j * nl + leg];
					for (int s = 0; s < ns; s++) {
						for (int u = 0; u < 2; u++) {
							int s2 = s, u2 = 0;
							if (!night) {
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
							}
							const int slot = w2 * ws + s * 2 + u;
							if (leg2 == nl) {
								for (int c = 0; c < nc; c++) {
									a[slot + c * cs] = (float)minf(a[slot + c * cs], 1.0);
								}
								continue;
							}
							const float *vl = leg2 == leg ? v.data() : plain[leg2].data();
							const float *cvl = leg2 == leg ? cv.data() : plain_c[leg2].data();
							const int st = site[e];
							const bool camp = dusk_ok && st >= 0 && !(leg2 == leg && !excluded.empty() && excluded[st]);
							const int un = day_next ? u2 : 0;
							for (int c = 0; c < nc; c++) {
								double val;
								if (night) {
									val = m;
									for (int jj = 0; jj <= m; jj++) {
										val += binom[m][jj] * vl[vi(e, fm, w2 + jj, c, s2, 0)];
									}
								} else {
									val = 1.0;
									for (int jj = 0; jj < 2; jj++) {
										val += binom[1][jj] * vl[vi(e, f1, w2 + jj, c, s2, un)];
									}
								}
								if (camp) {
									const int pts = night ? 1 : 0;
									double cval = 1.0;
									for (int jj = 0; jj < 2; jj++) {
										cval += binom[1][jj] * camp_next(vl, cvl, st, e, f1, pts, w2 + jj, c, s2);
									}
									val = minf(val, cval);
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
							const int un = (day_next && !night) ? u : 0;
							double val = 1.0;
							for (int jj = 0; jj < 2; jj++) {
								val += binom[1][jj] * v[vi(k, f1, w2 + jj, c, s, un)];
							}
							a[w2 * ws + c * cs + s * 2 + u] = (float)val;
						}
					}
				}
			}
		}
		const int kb = k * bs + f * ps;
		for (int w = 0; w < 8; w++) {
			for (int c = 0; c < nc; c++) {
				for (int su = 0; su < cs; su++) {
					double best = BIG;
					for (int n = 0; n <= c; n++) {
						best = minf(best, a[((w + n) % 8) * ws + (c - n) * cs + su]);
					}
					const int at = kb + w * ws + c * cs + su;
					change = std::max(change, std::abs((double)v[at] - best));
					v[at] = (float)best;
				}
			}
		}
	}
	const int st = site[k];
	if (st < 0 || (!excluded.empty() && excluded[st])) {
		return change;
	}
	{
		const bool night = f >= D;
		if (!night && f < D - dusk) {
			return change;
		}
		const int f1 = (f + 1) % C;
		for (int pts = 0; pts <= cmax; pts++) {
			const int pts1 = night ? std::min(pts + 1, cmax) : pts;
			for (int w = 0; w < 8; w++) {
				for (int c = 0; c < nc; c++) {
					for (int s = 0; s < ns; s++) {
						double val = 1.0;
						for (int jj = 0; jj < 2; jj++) {
							val += binom[1][jj] * camp_next(v.data(), cv.data(), st, k, f1, pts1, w + jj, c, s);
						}
						if (night) {
							val = minf(val, v[vi(k, f, w, std::min(c + pts, nc - 1), s, 0)]);
							val = minf(val, trade_spin(v.data(), k, f, pts, w, c, s));
						}
						val = minf(val, BIG);
						const int at = ci(st, f, pts, w, c, s);
						change = std::max(change, std::abs((double)cv[at] - val));
						cv[at] = (float)val;
					}
				}
			}
		}
	}
	return change;
}

// NightSolver._solve_night: value iteration by phase. Every turn moves the
// phase on (a move, a reefed move and its rests, a night at camp), so the
// values of phase f depend only on later phases': sweep the phases backwards,
// round the cycle, updating the blocks marked in each, until none is marked.
// A block whose values change by more than EPS marks itself and its
// predecessors in the phases that read phase f. The blocks of one phase are
// independent, so they are updated on several threads, with the same values as
// on one.
void NightCore::solve(int leg, const std::vector<uint8_t> &excluded, bool warm, std::vector<float> &v, std::vector<float> &cv) const {
	std::vector<std::vector<uint8_t>> dirty(C, std::vector<uint8_t>(nb, 0));
	if (!warm) {
		v.assign((size_t)nb * bs, (float)BIG);
		cv.assign((size_t)std::max(1, nsites * csz), (float)BIG);
		for (int f = 0; f < C; f++) {
			for (int k : water) {
				dirty[f][k] = 1;
			}
		}
	} else {
		v = plain[leg];
		cv = plain_c[leg];
		for (size_t s = 0; s < excluded.size(); s++) {
			if (excluded[s]) {
				const int at = site_block[s];
				for (int i = pred_start[at]; i < pred_start[at + 1]; i++) {
					for (int f = 0; f < C; f++) {
						dirty[f][pred_list[i]] = 1;
					}
				}
			}
		}
	}
	const int threads = std::max(1, std::min(16, (int)std::thread::hardware_concurrency()));
	std::vector<std::vector<float>> as(threads, std::vector<float>(ps));
	std::vector<int> list;
	std::vector<uint8_t> changed;
	bool any = true;
	while (any) {
		any = false;
		for (int f = C - 1; f >= 0; f--) {
			list.clear();
			for (int k : water) {
				if (dirty[f][k]) {
					list.push_back(k);
					dirty[f][k] = 0;
				}
			}
			if (list.empty()) {
				continue;
			}
			any = true;
			changed.assign(list.size(), 0);
			auto work = [&](int t, std::atomic<size_t> *next) {
				for (;;) {
					const size_t i0 = next->fetch_add(64);
					if (i0 >= list.size()) {
						return;
					}
					const size_t i1 = std::min(list.size(), i0 + 64);
					for (size_t i = i0; i < i1; i++) {
						changed[i] = update(list[i], f, leg, v, cv, excluded, as[t]) > EPS;
					}
				}
			};
			std::atomic<size_t> next(0);
			if (threads == 1 || list.size() < 256) {
				work(0, &next);
			} else {
				std::vector<std::thread> pool;
				for (int t = 1; t < threads; t++) {
					pool.emplace_back(work, t, &next);
				}
				work(0, &next);
				for (std::thread &th : pool) {
					th.join();
				}
			}
			for (size_t i = 0; i < list.size(); i++) {
				if (!changed[i]) {
					continue;
				}
				const int k = list[i];
				for (int f2 : readers[f]) {
					dirty[f2][k] = 1;
					for (int q = pred_start[k]; q < pred_start[k + 1]; q++) {
						dirty[f2][pred_list[q]] = 1;
					}
				}
			}
		}
	}
}

static PackedFloat32Array to_packed(const std::vector<float> &v) {
	PackedFloat32Array out;
	out.resize(v.size());
	std::copy(v.begin(), v.end(), out.ptrw());
	return out;
}

Array NightCore::solve_plain(int leg) {
	solve(leg, {}, false, plain[leg], plain_c[leg]);
	Array out;
	out.push_back(to_packed(plain[leg]));
	out.push_back(to_packed(plain_c[leg]));
	return out;
}

Array NightCore::solve_excluding(int leg, const PackedByteArray &excluded) {
	std::vector<float> v, cv;
	solve(leg, std::vector<uint8_t>(excluded.ptr(), excluded.ptr() + excluded.size()), true, v, cv);
	Array out;
	out.push_back(to_packed(v));
	out.push_back(to_packed(cv));
	return out;
}

void NightCore::_bind_methods() {
	ClassDB::bind_method(D_METHOD("setup", "dims", "p", "rests", "water", "site", "end", "spin", "end_leg", "spin_leg", "end1", "end1_leg", "pred_start", "pred_list"), &NightCore::setup);
	ClassDB::bind_method(D_METHOD("solve_plain", "leg"), &NightCore::solve_plain);
	ClassDB::bind_method(D_METHOD("solve_excluding", "leg", "excluded"), &NightCore::solve_excluding);
}
