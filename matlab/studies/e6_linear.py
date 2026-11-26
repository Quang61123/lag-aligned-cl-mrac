"""E6 mechanism: one roll axis of the inner loop, linear except for nothing (no saturation).

Plant      th'' = tau_r / J + d,   tau_r' = (tau_c - tau_r) / tau_m          (first-order actuator)
Measured   w_meas = w + n_w,  th_meas = th + n_th  (Gaussian, sigmas of design_specs.m, 1 kHz)
Nominal    a_bl = -k1 th_meas - k2 w_meas      (Ki = [100 14.142] of design_specs.m)
Adaptive   a_ad = -W' Phi,  Phi = [1, w/ws, a_bl/als]   (affine part of the inner regressor)
Command    tau_c = J (a_bl + a_ad)
Update     implicit composite law of ctrl_step.m: B = W + dt g (Phi s + kc R), W = (I + dt g kc Q)^-1 B,
           s = P12 th + P22 w (reference model at rest), target y = (w - w_f)/tau_f - a_f,
           Q' = lam (Phi_f Phi_f' - Q), R' = lam (Phi_f y - R)
Targets    commanded:   a_f filters a_cmd           (CL-att, tau_f = 50 ms)
           lag-aligned: a_f filters A a_cmd, A = 1/(tau_m s + 1)   (CL-Inner / CL-LPF)
           symmetric:   commanded, tau_f in {70, 100, 150, 200} ms on all filtered signals (E6)
Output     RMS increment of the command per step (activity proxy) for a 20 s hover with noise,
           and the RMS of the lag residual in the target, versus gain g.
"""
import numpy as np, json, sys

J = 0.004856; tau_m = 0.02; dt = 0.001; k1, k2 = 100.0, 14.142
P12, P22 = 0.005, 0.035708; ws, als = 3.0, 20.0; kc = 0.25; lam = 2.0
sig_w, sig_th = 0.01, 0.005   # sig_w and attitude noise sig_a of design_specs.m
T = 20.0; N = int(T / dt)


def dist(t):
    # torque disturbance / J (rad/s^2): bias, slow and fast sinusoids (dtau_amp 0.01 N m of design_specs.m -> ~2 rad/s^2)
    return 2.0 * (0.5 + np.sin(2*np.pi*0.5*t) + 0.5*np.sin(2*np.pi*3.0*t))


def run(g, target, tau_f, seed=1, mode='noise'):
    rs = np.random.default_rng(seed)
    nw = sig_w * rs.standard_normal(N); nth = sig_th * rs.standard_normal(N)
    if mode == 'track': nw[:] = 0; nth[:] = 0
    e2 = 0.0
    th = w = tau_r = 0.0
    W = np.zeros(3); Q = np.zeros((3, 3)); R = np.zeros(3)
    wf = 0.0; af = 0.0; Phf = np.zeros(3); ahat = 0.0     # ahat: A-filtered command (predictor)
    prev = None; inc2 = 0.0; res2 = 0.0; n5 = 0
    for k in range(N):
        thm = th + nth[k]; wm = w + nw[k]
        abl = -k1 * thm - k2 * wm
        Ph = np.array([1.0, wm / ws, abl / als])
        a = abl - W @ Ph
        tau_c = J * a
        if prev is not None and k * dt > 5:
            inc2 += (tau_c - prev) ** 2; n5 += 1
        prev = tau_c
        # composite update (state before filter updates, as in ctrl_step)
        s = P12 * thm + P22 * wm
        B = W + dt * g * (Ph * s + kc * R)
        W = np.linalg.solve(np.eye(3) + dt * g * kc * Q, B)
        y = (wm - wf) / tau_f - af
        Q += dt * lam * (np.outer(Phf, Phf) - Q); R += dt * lam * (Phf * y - R)
        wf += dt / tau_f * (wm - wf)
        aeff = ahat if target == 'lag' else a
        if k * dt > 5:
            res2 += (aeff - tau_r / J) ** 2     # lag residual: target input minus realized acceleration
        af += dt / tau_f * (aeff - af)
        Phf += dt / tau_f * (Ph - Phf)
        ahat += dt / tau_m * (a - ahat)
        # plant (exact zero-order-hold update is not needed at dt = 1 ms; Euler sub-steps of 0.1 ms)
        for _ in range(10):
            h = dt / 10
            tau_r += h * (tau_c - tau_r) / tau_m
            w += h * (tau_r / J + (dist(k*dt) if mode == 'track' else 0.0)); th += h * w
        if k * dt > 5: e2 += th ** 2
        if not np.isfinite(th) or abs(th) > 10:
            return dict(g=g, target=target, tau_f=tau_f, mode=mode, act=np.inf, res=np.inf, rms_th=np.inf, ok=False)
    return dict(g=g, target=target, tau_f=tau_f, mode=mode, act=np.sqrt(inc2 / n5) / J, res=np.sqrt(res2 / n5), rms_th=np.sqrt(e2 / n5), ok=True)


if __name__ == '__main__':
    gains = [50, 100, 200, 400, 800, 1600, 3200, 6400, 12800, 25600, 51200, 102400, 204800]
    cfgs = [('cmd', 0.05), ('lag', 0.05)] + [('cmd', t) for t in (0.07, 0.10, 0.15, 0.20)]
    rows = []
    for tgt, tf in cfgs:
        for g in gains:
            a = run(g, tgt, tf, mode='noise'); b = run(g, tgt, tf, mode='track')
            rows.append(dict(target=tgt, tau_f=tf, g=g, act=a['act'], res=a['res'], rms_th=b['rms_th'], res_track=b['res'], ok=a['ok'] and b['ok']))
            print(rows[-1], flush=True)
    a0 = run(0, 'cmd', 0.05, mode='noise'); b0 = run(0, 'cmd', 0.05, mode='track')
    rows.append(dict(target='nominal', tau_f=0.05, g=0, act=a0['act'], res=a0['res'], rms_th=b0['rms_th'], res_track=b0['res'], ok=True))
    print(rows[-1])
    json.dump(rows, open(sys.argv[1] if len(sys.argv) > 1 else 'e6_linear.json', 'w'), indent=1)
