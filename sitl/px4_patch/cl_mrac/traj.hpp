// Port of traj_ref.m, cases 2 (S2 photo path) and 3 (hover set-point).
#pragma once
#include <cmath>
namespace clmrac {
inline void mower_path(double s, double p[3], double dp[3], double ddp[3])
{
	const double L = 10, R = 1.5, Lc = M_PI * R, Lp = L + Lc;
	const double k = std::floor(s / Lp), r = s - k * Lp;
	const double dirx = 1 - 2 * std::fmod(k, 2.0);
	const double x0 = (1 - dirx) / 2 * L, y0 = 2 * R * k;
	for (int i = 0; i < 3; i++) { p[i] = dp[i] = ddp[i] = 0; }
	if (r < L) { p[0] = x0 + dirx * r; p[1] = y0; dp[0] = dirx; }
	else {
		const double th = (r - L) / R, cx = x0 + dirx * L, cy = y0 + R;
		p[0] = cx + dirx * R * std::sin(th); p[1] = cy - R * std::cos(th);
		dp[0] = dirx * std::cos(th); dp[1] = std::sin(th);
		ddp[0] = -dirx * std::sin(th) / R; ddp[1] = std::cos(th) / R;
	}
}
// ref = [p(3) v(3) a(3) psi]
inline void traj_ref(double t, int id, double ref[10])
{
	for (int i = 0; i < 10; i++) ref[i] = 0;
	if (id == 2) {
		const double T0 = 6, H = 9;
		if (t < T0) {
			const double x = t / T0;
			ref[2] = H * (10 * x * x * x - 15 * x * x * x * x + 6 * std::pow(x, 5));
			ref[5] = H * (30 * x * x - 60 * x * x * x + 30 * x * x * x * x) / T0;
			ref[8] = H * (60 * x - 180 * x * x + 120 * x * x * x) / (T0 * T0);
		} else {
			const double V = 2, Tr = 2, tp = t - T0;
			double s, sd, sdd;
			if (tp < Tr) { const double x = tp / Tr; s = V * Tr * (x * x * x - x * x * x * x / 2); sd = V * (3 * x * x - 2 * x * x * x); sdd = V * (6 * x - 6 * x * x) / Tr; }
			else { s = V * Tr * 0.5 + V * (tp - Tr); sd = V; sdd = 0; }
			double pp[3], dp[3], ddp[3]; mower_path(s, pp, dp, ddp);
			for (int i = 0; i < 3; i++) { ref[i] = pp[i]; ref[3 + i] = dp[i] * sd; ref[6 + i] = ddp[i] * sd * sd + dp[i] * sdd; }
			ref[2] += H;
		}
	} else if (id == 3) {
		ref[0] = 0; ref[1] = 0; ref[2] = 2;   // hover 2 m above the start point
	}
}
}
