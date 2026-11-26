// cl_mrac_core.hpp
// Header-only C++ port of ctrl_step.m (controller types 1 and 2).
//   type 1 : nominal LQR cascade (no adaptation)
//   type 2 : RBF-NN MRAC family with composite learning; CL-Both guarded =
//            go 1280, gi 12800, kc 0.25, lambda 2, l = 0, realized-input
//            target with the nominal motor predictor in both loops.
// Frames follow the MATLAB code: world z up, body z up (thrust along +b3),
// quaternions scalar first, body-to-world.  The PX4 wrapper converts
// NED/FRD <-> this convention.  Double precision throughout.
// No dynamic allocation; safe for a PX4 work-queue callback.
#pragma once
#include <cmath>
#include <cstring>

namespace clmrac {

constexpr int NO = 15;   // outer regressor size
constexpr int NI = 18;   // inner regressor size

struct Params {
	double m0, g, J0[3];
	double Ko[2], Ki[2];
	double Po12, Po22, Pi12, Pi22;
	double tilt_max, wmax, tau_m0;
	double vs, as, ws, als, rbf_w;
	double M[4][4];      // [T; tau] = M * Omega^2  (tau in the z-up body frame)
	double Minv[4][4];
};

struct Config {
	int type;            // 1 LQR, 2 adaptive
	double lo, li, go, gi, kco, kci, lam, tauf, Wmax_o, Wmax_i;
	int motmod, predict_outer, predict_inner, ueff;
	double tau_e;        // first-order filter (s) on the measurements seen by the adaptive part; 0 = off
};

struct State {
	double zm[6], qm[4], wm[3];
	double vf[3], uof[3], Phof[NO];
	double wf[3], uif[3], Phif[NI];
	double Wo[NO][3], Wi[NI][3];
	double Qo[NO][NO], Ro[NO][3], Qi[NI][NI], Ri[NI][3];
	double Omh[4];
	double ye[13]; int ye_init;   // filtered measurement for the adaptive part
};

struct Aux {           // diagnostics for logging
	double ulim[3], uad[3], alpha[3], aad[3], T, tau[3];
	double eo[3], etil[3], eR[3];
};

// ---------------------------------------------------------------- helpers
inline void quatmul(const double a[4], const double b[4], double r[4])
{
	r[0] = a[0] * b[0] - a[1] * b[1] - a[2] * b[2] - a[3] * b[3];
	r[1] = a[0] * b[1] + b[0] * a[1] + (a[2] * b[3] - a[3] * b[2]);
	r[2] = a[0] * b[2] + b[0] * a[2] + (a[3] * b[1] - a[1] * b[3]);
	r[3] = a[0] * b[3] + b[0] * a[3] + (a[1] * b[2] - a[2] * b[1]);
}

inline void quat2R(const double q[4], double R[3][3])
{
	const double q0 = q[0], q1 = q[1], q2 = q[2], q3 = q[3];
	R[0][0] = 1 - 2 * (q2 * q2 + q3 * q3); R[0][1] = 2 * (q1 * q2 - q0 * q3); R[0][2] = 2 * (q1 * q3 + q0 * q2);
	R[1][0] = 2 * (q1 * q2 + q0 * q3); R[1][1] = 1 - 2 * (q1 * q1 + q3 * q3); R[1][2] = 2 * (q2 * q3 - q0 * q1);
	R[2][0] = 2 * (q1 * q3 - q0 * q2); R[2][1] = 2 * (q2 * q3 + q0 * q1); R[2][2] = 1 - 2 * (q1 * q1 + q2 * q2);
}

inline void R2quat(const double R[3][3], double q[4])
{
	const double tr = R[0][0] + R[1][1] + R[2][2];
	double s;
	if (tr > 0) {
		s = 2 * std::sqrt(tr + 1);
		q[0] = 0.25 * s; q[1] = (R[2][1] - R[1][2]) / s; q[2] = (R[0][2] - R[2][0]) / s; q[3] = (R[1][0] - R[0][1]) / s;
	} else if (R[0][0] > R[1][1] && R[0][0] > R[2][2]) {
		s = 2 * std::sqrt(1 + R[0][0] - R[1][1] - R[2][2]);
		q[0] = (R[2][1] - R[1][2]) / s; q[1] = 0.25 * s; q[2] = (R[0][1] + R[1][0]) / s; q[3] = (R[0][2] + R[2][0]) / s;
	} else if (R[1][1] > R[2][2]) {
		s = 2 * std::sqrt(1 + R[1][1] - R[0][0] - R[2][2]);
		q[0] = (R[0][2] - R[2][0]) / s; q[1] = (R[0][1] + R[1][0]) / s; q[2] = 0.25 * s; q[3] = (R[1][2] + R[2][1]) / s;
	} else {
		s = 2 * std::sqrt(1 + R[2][2] - R[0][0] - R[1][1]);
		q[0] = (R[1][0] - R[0][1]) / s; q[1] = (R[0][2] + R[2][0]) / s; q[2] = (R[1][2] + R[2][1]) / s; q[3] = 0.25 * s;
	}
	if (q[0] < 0) { for (int i = 0; i < 4; i++) q[i] = -q[i]; }
	const double n = std::sqrt(q[0] * q[0] + q[1] * q[1] + q[2] * q[2] + q[3] * q[3]);
	for (int i = 0; i < 4; i++) q[i] /= n;
}

inline void cross(const double a[3], const double b[3], double c[3])
{
	c[0] = a[1] * b[2] - a[2] * b[1];
	c[1] = a[2] * b[0] - a[0] * b[2];
	c[2] = a[0] * b[1] - a[1] * b[0];
}

inline double norm3(const double a[3]) { return std::sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2]); }

// 2*vec(qa^{-1} (x) qb), shortest representative
inline void qerr(const double qa[4], const double qb[4], double e[3])
{
	const double qai[4] = {qa[0], -qa[1], -qa[2], -qa[3]};
	double qe[4];
	quatmul(qai, qb, qe);
	const double s = (qe[0] < 0) ? -1.0 : 1.0;
	for (int i = 0; i < 3; i++) e[i] = 2 * s * qe[i + 1];
}

inline void rbf(const double xn[3], double w, double out[8])
{
	// centres: ndgrid([-1 1],[-1 1],[-1 1]) in column-major order (first index fastest)
	int n = 0;
	for (int k = 0; k < 2; k++) for (int j = 0; j < 2; j++) for (int i = 0; i < 2; i++) {
				const double c[3] = {i ? 1.0 : -1.0, j ? 1.0 : -1.0, k ? 1.0 : -1.0};
				double d2 = 0;
				for (int a = 0; a < 3; a++) { const double d = c[a] - xn[a]; d2 += d * d; }
				out[n++] = std::exp(-d2 / (2 * w * w));
			}
}

inline void phi_outer(const double v[3], const double ubl[3], const Params &P, double Ph[NO])
{
	double vn[3] = {v[0] / P.vs, v[1] / P.vs, v[2] / P.vs};
	Ph[0] = 1;
	for (int i = 0; i < 3; i++) { Ph[1 + i] = vn[i]; Ph[4 + i] = ubl[i] / P.as; }
	rbf(vn, P.rbf_w, Ph + 7);
}

inline void phi_inner(const double w[3], const double abl[3], const Params &P, double Ph[NI])
{
	double wn[3] = {w[0] / P.ws, w[1] / P.ws, w[2] / P.ws};
	Ph[0] = 1;
	for (int i = 0; i < 3; i++) { Ph[1 + i] = wn[i]; Ph[4 + i] = abl[i] / P.als; }
	Ph[7] = wn[1] * wn[2]; Ph[8] = wn[2] * wn[0]; Ph[9] = wn[0] * wn[1];
	rbf(wn, P.rbf_w, Ph + 10);
}

// Solve (I + c Q) X = B in place (B: n x 3) by Cholesky; Q symmetric PSD.
template<int N>
inline void implicit_solve(const double Q[N][N], double c, double B[N][3])
{
	static thread_local double L[N][N];
	for (int i = 0; i < N; i++) for (int j = 0; j <= i; j++) {
			double s = (i == j ? 1.0 : 0.0) + c * 0.5 * (Q[i][j] + Q[j][i]);
			for (int k = 0; k < j; k++) s -= L[i][k] * L[j][k];
			if (i == j) L[i][i] = std::sqrt(s); else L[i][j] = s / L[j][j];
		}
	for (int col = 0; col < 3; col++) {
		double y[N];
		for (int i = 0; i < N; i++) { double s = B[i][col]; for (int k = 0; k < i; k++) s -= L[i][k] * y[k]; y[i] = s / L[i][i]; }
		for (int i = N - 1; i >= 0; i--) { double s = y[i]; for (int k = i + 1; k < N; k++) s -= L[k][i] * B[k][col]; B[i][col] = s / L[i][i]; }
	}
}

template<int N>
inline void proj_fro(double W[N][3], double Wmax)
{
	double s = 0;
	for (int i = 0; i < N; i++) for (int j = 0; j < 3; j++) s += W[i][j] * W[i][j];
	s = std::sqrt(s);
	if (s > Wmax) { const double f = Wmax / s; for (int i = 0; i < N; i++) for (int j = 0; j < 3; j++) W[i][j] *= f; }
}

// ---------------------------------------------------------------- init
inline void init(State &x, const Params &P, const double p0[3], double psi0)
{
	std::memset(&x, 0, sizeof(x));
	for (int i = 0; i < 3; i++) x.zm[i] = p0[i];
	x.qm[0] = std::cos(psi0 / 2); x.qm[3] = std::sin(psi0 / 2);
	const double k = P.M[0][0];
	const double wh = std::sqrt(P.m0 * P.g / (4 * k));
	for (int i = 0; i < 4; i++) x.Omh[i] = wh;
}

// ---------------------------------------------------------------- step
// y = [p(3) v(3) q(4) w(3)], ref = [pd(3) vd(3) ad(3) psid]; Wc out (rad/s)
inline void step(State &x, const double y[13], const double ref[10], const Params &P,
		 const Config &C, double dt, double Wc[4], Aux *aux = nullptr)
{
	const double *p = y, *v = y + 3, *w = y + 10;
	double q[4]; { const double n = std::sqrt(y[6] * y[6] + y[7] * y[7] + y[8] * y[8] + y[9] * y[9]); for (int i = 0; i < 4; i++) q[i] = y[6 + i] / n; }
	// measurement seen by the adaptive part (regressors, adaptation errors, targets)
	double yA[13];
	if (C.tau_e > 0) {
		if (!x.ye_init) { for (int i = 0; i < 13; i++) x.ye[i] = y[i]; x.ye_init = 1; }
		else {
			double yq[13]; for (int i = 0; i < 13; i++) yq[i] = y[i];
			const double dq = x.ye[6] * y[6] + x.ye[7] * y[7] + x.ye[8] * y[8] + x.ye[9] * y[9];
			if (dq < 0) { for (int i = 6; i < 10; i++) yq[i] = -y[i]; }
			const double a = dt / C.tau_e;
			for (int i = 0; i < 13; i++) x.ye[i] += a * (yq[i] - x.ye[i]);
		}
		for (int i = 0; i < 13; i++) yA[i] = x.ye[i];
	} else { for (int i = 0; i < 13; i++) yA[i] = y[i]; }
	const double *pA = yA, *vA = yA + 3, *wA = yA + 10;
	double qA[4]; { const double n = std::sqrt(yA[6] * yA[6] + yA[7] * yA[7] + yA[8] * yA[8] + yA[9] * yA[9]); for (int i = 0; i < 4; i++) qA[i] = yA[6 + i] / n; }
	const double *pd = ref, *vd = ref + 3, *ad = ref + 6; const double psid = ref[9];
	const double k1o = P.Ko[0], k2o = P.Ko[1], k1i = P.Ki[0], k2i = P.Ki[1];

	// ================= OUTER
	const double *pm = x.zm, *vm = x.zm + 3;
	double ubl[3], eo[6], so[3], ublA[3];
	for (int i = 0; i < 3; i++) {
		ubl[i] = ad[i] - k1o * (p[i] - pd[i]) - k2o * (v[i] - vd[i]);
		ublA[i] = ad[i] - k1o * (pA[i] - pd[i]) - k2o * (vA[i] - vd[i]);
		eo[i] = p[i] - pm[i]; eo[3 + i] = v[i] - vm[i];
		so[i] = P.Po12 * (pA[i] - pm[i]) + P.Po22 * (vA[i] - vm[i]);
	}
	double Pho[NO]; phi_outer(vA, ublA, P, Pho);
	double uad[3] = {0, 0, 0};
	if (C.type == 2) {
		for (int j = 0; j < 3; j++) { double s = 0; for (int i = 0; i < NO; i++) s += x.Wo[i][j] * Pho[i]; uad[j] = -s; }
	}
	double u[3]; for (int i = 0; i < 3; i++) u[i] = ubl[i] + uad[i];
	double F[3] = {P.m0 * u[0], P.m0 * u[1], P.m0 * (u[2] + P.g)};
	F[2] = std::fmax(F[2], 0.2 * P.m0 * P.g);
	{ const double Fxy = std::sqrt(F[0] * F[0] + F[1] * F[1]); const double Fmax = std::tan(P.tilt_max) * F[2];
	  if (Fxy > Fmax) { F[0] *= Fmax / Fxy; F[1] *= Fmax / Fxy; } }
	double ulim[3] = {F[0] / P.m0, F[1] / P.m0, F[2] / P.m0 - P.g};
	double R[3][3]; quat2R(q, R);
	const double T = F[0] * R[0][2] + F[1] * R[1][2] + F[2] * R[2][2];
	double b3[3]; { const double n = norm3(F); for (int i = 0; i < 3; i++) b3[i] = F[i] / n; }
	const double b1c[3] = {std::cos(psid), std::sin(psid), 0};
	double b2[3]; cross(b3, b1c, b2); { const double n = norm3(b2); for (int i = 0; i < 3; i++) b2[i] /= n; }
	double b1[3]; cross(b2, b3, b1);
	double Rd[3][3]; for (int i = 0; i < 3; i++) { Rd[i][0] = b1[i]; Rd[i][1] = b2[i]; Rd[i][2] = b3[i]; }
	double qd[4]; R2quat(Rd, qd);

	// ================= INNER
	double qm[4]; { const double n = std::sqrt(x.qm[0] * x.qm[0] + x.qm[1] * x.qm[1] + x.qm[2] * x.qm[2] + x.qm[3] * x.qm[3]); for (int i = 0; i < 4; i++) qm[i] = x.qm[i] / n; }
	const double *wm = x.wm;
	double eR[3], eRm[3], etil[3], abl[3], si[3], eRA[3], etilA[3], ablA[3];
	qerr(qd, q, eR); qerr(qd, qm, eRm); qerr(qm, q, etil);
	qerr(qd, qA, eRA); qerr(qm, qA, etilA);
	for (int i = 0; i < 3; i++) {
		abl[i] = -k1i * eR[i] - k2i * w[i];
		ablA[i] = -k1i * eRA[i] - k2i * wA[i];
		si[i] = P.Pi12 * etilA[i] + P.Pi22 * (wA[i] - wm[i]);
	}
	double Phi[NI]; phi_inner(wA, ablA, P, Phi);
	double aad[3] = {0, 0, 0};
	if (C.type == 2) {
		for (int j = 0; j < 3; j++) { double s = 0; for (int i = 0; i < NI; i++) s += x.Wi[i][j] * Phi[i]; aad[j] = -s; }
	}
	double alpha[3]; for (int i = 0; i < 3; i++) alpha[i] = abl[i] + aad[i];
	double Jw[3] = {P.J0[0] * w[0], P.J0[1] * w[1], P.J0[2] * w[2]};
	double wxJw[3]; cross(w, Jw, wxJw);
	double tau[3]; for (int i = 0; i < 3; i++) tau[i] = P.J0[i] * alpha[i] + wxJw[i];
	double RA[3][3]; quat2R(qA, RA);
	double JwA[3] = {P.J0[0] * wA[0], P.J0[1] * wA[1], P.J0[2] * wA[2]};
	double wxJwA[3]; cross(wA, JwA, wxJwA);
	const double cmd[4] = {T, tau[0], tau[1], tau[2]};
	const double wmax2 = P.wmax * P.wmax;
	for (int r = 0; r < 4; r++) {
		double O2 = 0; for (int c = 0; c < 4; c++) O2 += P.Minv[r][c] * cmd[c];
		Wc[r] = std::sqrt(std::fmin(std::fmax(O2, 0.0), wmax2));
	}

	// ================= ADAPTATION
	if (C.type == 2) {
		// outer
		if (C.kco > 0) {
			double B[NO][3];
			for (int i = 0; i < NO; i++) for (int j = 0; j < 3; j++) B[i][j] = x.Wo[i][j] + dt * C.go * (Pho[i] * so[j] + C.kco * x.Ro[i][j]);
			implicit_solve<NO>(x.Qo, dt * C.go * C.kco, B);
			double yo[3]; for (int j = 0; j < 3; j++) yo[j] = (vA[j] - x.vf[j]) / C.tauf - x.uof[j];
			for (int i = 0; i < NO; i++) {
				for (int j = 0; j < NO; j++) x.Qo[i][j] += dt * C.lam * (x.Phof[i] * x.Phof[j] - x.Qo[i][j]);
				for (int j = 0; j < 3; j++) x.Ro[i][j] += dt * C.lam * (x.Phof[i] * yo[j] - x.Ro[i][j]);
			}
			std::memcpy(x.Wo, B, sizeof(B));
		} else {
			for (int i = 0; i < NO; i++) for (int j = 0; j < 3; j++) x.Wo[i][j] += dt * C.go * Pho[i] * so[j];
		}
		proj_fro<NO>(x.Wo, C.Wmax_o);
		for (int j = 0; j < 3; j++) x.vf[j] += dt / C.tauf * (vA[j] - x.vf[j]);
		double Th = T;
		if (C.motmod == 1 && C.predict_outer) { Th = 0; for (int i = 0; i < 4; i++) Th += P.M[0][i] * x.Omh[i] * x.Omh[i]; }
		double ueff[3];
		if (C.ueff == 1) { for (int j = 0; j < 3; j++) ueff[j] = RA[j][2] * Th / P.m0; ueff[2] -= P.g; }
		else { for (int j = 0; j < 3; j++) ueff[j] = ulim[j]; }
		for (int j = 0; j < 3; j++) x.uof[j] += dt / C.tauf * (ueff[j] - x.uof[j]);
		for (int i = 0; i < NO; i++) x.Phof[i] += dt / C.tauf * (Pho[i] - x.Phof[i]);
		// inner
		if (C.kci > 0) {
			double B[NI][3];
			for (int i = 0; i < NI; i++) for (int j = 0; j < 3; j++) B[i][j] = x.Wi[i][j] + dt * C.gi * (Phi[i] * si[j] + C.kci * x.Ri[i][j]);
			implicit_solve<NI>(x.Qi, dt * C.gi * C.kci, B);
			double yi[3]; for (int j = 0; j < 3; j++) yi[j] = (wA[j] - x.wf[j]) / C.tauf - x.uif[j];
			for (int i = 0; i < NI; i++) {
				for (int j = 0; j < NI; j++) x.Qi[i][j] += dt * C.lam * (x.Phif[i] * x.Phif[j] - x.Qi[i][j]);
				for (int j = 0; j < 3; j++) x.Ri[i][j] += dt * C.lam * (x.Phif[i] * yi[j] - x.Ri[i][j]);
			}
			std::memcpy(x.Wi, B, sizeof(B));
		} else {
			for (int i = 0; i < NI; i++) for (int j = 0; j < 3; j++) x.Wi[i][j] += dt * C.gi * Phi[i] * si[j];
		}
		proj_fro<NI>(x.Wi, C.Wmax_i);
		for (int j = 0; j < 3; j++) x.wf[j] += dt / C.tauf * (wA[j] - x.wf[j]);
		double aeff[3];
		if (C.motmod == 1 && C.predict_inner) {
			double tauh[3];
			for (int r = 0; r < 3; r++) { tauh[r] = 0; for (int i = 0; i < 4; i++) tauh[r] += P.M[r + 1][i] * x.Omh[i] * x.Omh[i]; }
			for (int j = 0; j < 3; j++) aeff[j] = (tauh[j] - wxJwA[j]) / P.J0[j];
		} else { for (int j = 0; j < 3; j++) aeff[j] = alpha[j]; }
		for (int j = 0; j < 3; j++) x.uif[j] += dt / C.tauf * (aeff[j] - x.uif[j]);
		for (int i = 0; i < NI; i++) x.Phif[i] += dt / C.tauf * (Phi[i] - x.Phif[i]);
	}

	// ================= REFERENCE MODELS
	double pm_n[3], vm_n[3];
	for (int i = 0; i < 3; i++) {
		pm_n[i] = pm[i] + dt * (vm[i] + C.lo * (p[i] - pm[i]));
		vm_n[i] = vm[i] + dt * (ad[i] - k1o * (pm[i] - pd[i]) - k2o * (vm[i] - vd[i]) + C.lo * (v[i] - vm[i]));
	}
	double wm_n[3]; for (int i = 0; i < 3; i++) wm_n[i] = wm[i] + dt * (-k1i * eRm[i] - k2i * wm[i] + C.li * (w[i] - wm[i]));
	const double om[4] = {0, wm[0] + C.li * etil[0], wm[1] + C.li * etil[1], wm[2] + C.li * etil[2]};
	double dq[4]; quatmul(qm, om, dq);
	double qn[4]; for (int i = 0; i < 4; i++) qn[i] = qm[i] + dt * 0.5 * dq[i];
	{ const double n = std::sqrt(qn[0] * qn[0] + qn[1] * qn[1] + qn[2] * qn[2] + qn[3] * qn[3]); for (int i = 0; i < 4; i++) x.qm[i] = qn[i] / n; }
	for (int i = 0; i < 3; i++) { x.zm[i] = pm_n[i]; x.zm[3 + i] = vm_n[i]; x.wm[i] = wm_n[i]; }
	for (int i = 0; i < 4; i++) x.Omh[i] += dt / P.tau_m0 * (Wc[i] - x.Omh[i]);

	if (aux) {
		for (int i = 0; i < 3; i++) {
			aux->ulim[i] = ulim[i]; aux->uad[i] = uad[i]; aux->alpha[i] = alpha[i]; aux->aad[i] = aad[i];
			aux->tau[i] = tau[i]; aux->eo[i] = eo[i]; aux->etil[i] = etil[i]; aux->eR[i] = eR[i];
		}
		aux->T = T;
	}
}

// Build M (Omega^2 -> [T; tau_zup_body]) for the plus layout of design_specs.m.
inline void M_plus(double k, double b, double l, double M[4][4])
{
	const double m[4][4] = {{k, k, k, k}, {0, -l * k, 0, l * k}, {-l * k, 0, l * k, 0}, {b, -b, b, -b}};
	std::memcpy(M, m, sizeof(m));
}

inline bool inv4(const double A[4][4], double Ai[4][4])
{
	double a[4][8];
	for (int i = 0; i < 4; i++) for (int j = 0; j < 8; j++) a[i][j] = j < 4 ? A[i][j] : (j - 4 == i ? 1 : 0);
	for (int c = 0; c < 4; c++) {
		int piv = c; for (int r = c + 1; r < 4; r++) if (std::fabs(a[r][c]) > std::fabs(a[piv][c])) piv = r;
		if (std::fabs(a[piv][c]) < 1e-18) return false;
		for (int j = 0; j < 8; j++) { const double t = a[c][j]; a[c][j] = a[piv][j]; a[piv][j] = t; }
		const double d = a[c][c]; for (int j = 0; j < 8; j++) a[c][j] /= d;
		for (int r = 0; r < 4; r++) if (r != c) { const double f = a[r][c]; for (int j = 0; j < 8; j++) a[r][j] -= f * a[c][j]; }
	}
	for (int i = 0; i < 4; i++) for (int j = 0; j < 4; j++) Ai[i][j] = a[i][j + 4];
	return true;
}

} // namespace clmrac
