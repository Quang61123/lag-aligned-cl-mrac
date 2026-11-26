"""E1 analysis: E1a table, E1b selection (CL-LPF vs CL-Both), E1c curve, decision inputs.
Usage: python3 agent_r4_E1_analysis.py <E1 dir with E1a.csv,E1b_grid.csv,E1c_grid.csv,E1_raw.csv> <agent_grids.csv> <filter_ablation.csv> <out_dir>"""
import sys, os, json, numpy as np, pandas as pd
import matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
plt.rcParams.update({'font.family': 'serif', 'font.size': 9, 'legend.fontsize': 8, 'xtick.labelsize': 8.5, 'ytick.labelsize': 8.5})
D, GRf, FAf, OUT = sys.argv[1:5]; os.makedirs(OUT, exist_ok=True)
A = pd.read_csv(os.path.join(D, 'E1a.csv')); Bg = pd.read_csv(os.path.join(D, 'E1b_grid.csv')); Cg = pd.read_csv(os.path.join(D, 'E1c_grid.csv'))
raw = pd.read_csv(os.path.join(D, 'E1_raw.csv')); GR = pd.read_csv(GRf); FA = pd.read_csv(FAf)
BUD = 13.0266788258151; LQR7 = BUD / 1.05
lqr_nom = raw[(raw.part == 'E1b') & (raw.cfg == 'LQR')].DW.iloc[0]
lqr_60 = raw[(raw.part == 'E1c') & (raw.cfg == 'LQR')].DW.iloc[0]
res = {'LQR_S7_nominal': lqr_nom, 'LQR_S7_tau60': lqr_60}
# ---------------- E1a
piv = A.pivot_table(index=['tau_m_ms', 'gamma_o'], columns='Config', values=['J_mm', 'DHATP_S4', 'dlag_o_mean', 'dlag_i_mean'])
piv.to_csv(os.path.join(OUT, 'E1a_pivot.csv'))
gap = []
for tm in sorted(A.tau_m_ms.unique()):
    for go in sorted(A.gamma_o.unique()):
        q = A[(A.tau_m_ms == tm) & (A.gamma_o == go)].set_index('Config')
        gap.append(dict(tau_m_ms=tm, gamma_o=go, J_att=q.J_mm['CL-att'], J_inner=q.J_mm['CL-Inner'], J_both=q.J_mm['CL-Both'], J_matched=q.J_mm['CL-Both-matched'],
                        dJ_att_minus_both=q.J_mm['CL-att'] - q.J_mm['CL-Both'], dJ_att_minus_matched=q.J_mm['CL-att'] - q.J_mm['CL-Both-matched'],
                        D_att=q.DHATP_S4['CL-att'], D_both=q.DHATP_S4['CL-Both'], D_matched=q.DHATP_S4['CL-Both-matched'],
                        dD_att_minus_both=q.DHATP_S4['CL-att'] - q.DHATP_S4['CL-Both'], dD_att_minus_matched=q.DHATP_S4['CL-att'] - q.DHATP_S4['CL-Both-matched'],
                        lag_o_att=q.dlag_o_mean['CL-att'], lag_o_both=q.dlag_o_mean['CL-Both'], lag_o_matched=q.dlag_o_mean['CL-Both-matched'],
                        lag_i_att=q.dlag_i_mean['CL-att'], lag_i_both=q.dlag_i_mean['CL-Both'], lag_i_matched=q.dlag_i_mean['CL-Both-matched']))
GAP = pd.DataFrame(gap); GAP.to_csv(os.path.join(OUT, 'E1a_gaps.csv'), index=False)
g2560 = GAP[GAP.gamma_o == 2560].sort_values('tau_m_ms')
res['E1a_dJ_2560'] = dict(zip(g2560.tau_m_ms.astype(int).astype(str), g2560.dJ_att_minus_both.round(3)))
res['E1a_dJ_matched_2560'] = dict(zip(g2560.tau_m_ms.astype(int).astype(str), g2560.dJ_att_minus_matched.round(3)))
res['E1a_dD_2560'] = dict(zip(g2560.tau_m_ms.astype(int).astype(str), g2560.dD_att_minus_both.round(4)))
res['E1a_dD_matched_2560'] = dict(zip(g2560.tau_m_ms.astype(int).astype(str), g2560.dD_att_minus_matched.round(4)))
mono = lambda v: all(np.diff(v) > 0)
res['E1a_both_better_J_all_tau_2560'] = bool((g2560.dJ_att_minus_both > 0).all())
res['E1a_both_better_D_all_tau_2560'] = bool((g2560.dD_att_minus_both > 0).all())
res['E1a_J_benefit_grows'] = bool(mono(g2560.dJ_att_minus_both.values)); res['E1a_D_benefit_grows'] = bool(mono(g2560.dD_att_minus_both.values))
res['E1a_J_benefit_grows_matched'] = bool(mono(g2560.dJ_att_minus_matched.values)); res['E1a_D_benefit_grows_matched'] = bool(mono(g2560.dD_att_minus_matched.values))
# ---------------- E1b selection (seed-1 rule) at 1.05 and 1.25
def best(df, budget):
    q = df[df.S7Completed.astype(bool) & np.isfinite(df.J_mm) & (df.DW7 <= budget)]
    return q.loc[q.J_mm.idxmin()] if len(q) else None
L = Bg[Bg.Config == 'CL-LPF']; rows = []
def fam(name):
    q = GR[(GR.Family == name)].copy(); cfg = q.Cfg.str.strip('[]').str.split(expand=True).astype(float)
    q = q[(cfg[1] == 0) & (cfg[2] == 0.25) & (cfg[3] == 2)]; q['gamma_o'] = cfg[0][q.index]; q['tau_ms'] = 0
    return q.rename(columns={})[['gamma_o', 'tau_ms', 'J_mm', 'DW7', 'S7Completed', 'DWflight']]
both = fam('CL-Both'); att = fam('CL-att')
for bf in (1.05, 1.25):
    for name, df in (('CL-LPF', L), ('CL-Both', both), ('CL-att', att)):
        b = best(df, bf * LQR7)
        rows.append(dict(Case=name, Budget=bf, tau_ms=None if b is None else b.tau_ms, gamma_o=None if b is None else b.gamma_o,
                         J_mm=np.inf if b is None else b.J_mm, DW7=np.nan if b is None else b.DW7, DWflight=np.nan if b is None else b.DWflight))
    # per tau_LP best
    for tl in sorted(L.tau_ms.unique()):
        b = best(L[L.tau_ms == tl], bf * LQR7)
        rows.append(dict(Case='CL-LPF tau=%g' % tl, Budget=bf, tau_ms=tl, gamma_o=None if b is None else b.gamma_o,
                         J_mm=np.inf if b is None else b.J_mm, DW7=np.nan if b is None else b.DW7, DWflight=np.nan if b is None else b.DWflight))
SEL = pd.DataFrame(rows); SEL.to_csv(os.path.join(OUT, 'E1_selection.csv'), index=False)
s = SEL.set_index(['Case', 'Budget'])
res['E1b_J105'] = {k: float(s.loc[(k, 1.05)].J_mm) for k in ('CL-LPF', 'CL-Both', 'CL-att')}
res['E1b_J125'] = {k: float(s.loc[(k, 1.25)].J_mm) for k in ('CL-LPF', 'CL-Both', 'CL-att')}
res['E1b_LPF_sel_105'] = dict(tau_ms=float(s.loc[('CL-LPF', 1.05)].tau_ms), gamma_o=float(s.loc[('CL-LPF', 1.05)].gamma_o))
res['E1b_gap105_LPF_minus_Both'] = res['E1b_J105']['CL-LPF'] - res['E1b_J105']['CL-Both']
# cross-check of the archived CL-Both grid on this machine
xc = Bg[Bg.Config == 'PRED-both'].merge(both, on='gamma_o', suffixes=('_now', '_arch'))
res['E1b_crosscheck_maxdiff_mm'] = float(np.max(np.abs(xc.J_mm_now - xc.J_mm_arch))) if len(xc) else None
# ---------------- E1c (plant 60 ms)
cur = []
for t0 in sorted(set(Cg.tau_ms.unique()) | {20, 30, 80}):
    q = Cg[Cg.tau_ms == t0]
    if len(q):
        b5 = best(q, 1.05 * lqr_60); b25 = best(q, 1.25 * lqr_60); src = 'E1c grid'
        J5 = np.inf if b5 is None else b5.J_mm; J25 = np.inf if b25 is None else b25.J_mm; g5 = None if b5 is None else b5.gamma_o
    else:
        r = FA[(FA.tau_m_ms == 60) & (FA.tau_LP_ms == t0)].iloc[0]; J5, J25, g5, src = r.J105_mm, r.J125_mm, r.go105, 'archived filter_ablation.csv'
    cur.append(dict(tau_m0_ms=t0, ratio=t0 / 60, J105_mm=J5, gamma_o105=g5, J125_mm=J25, source=src))
CUR = pd.DataFrame(cur).sort_values('tau_m0_ms'); CUR.to_csv(os.path.join(OUT, 'E1c_curve.csv'), index=False)
for t0 in (40, 60):
    r = FA[(FA.tau_m_ms == 60) & (FA.tau_LP_ms == t0)].iloc[0]; c = CUR[CUR.tau_m0_ms == t0].iloc[0]
    res['E1c_crosscheck_%d' % t0] = dict(now=float(c.J105_mm), archived=float(r.J105_mm))
i = CUR.J105_mm.idxmin(); res['E1c_opt_tau_m0_ms'] = float(CUR.loc[i].tau_m0_ms); res['E1c_opt_J105'] = float(CUR.loc[i].J105_mm)
res['E1c_J105_at_matched'] = float(CUR[CUR.tau_m0_ms == 60].J105_mm.iloc[0])
fig, ax = plt.subplots(1, 2, figsize=(7.0, 2.8))
ax[0].plot(CUR.ratio, CUR.J105_mm, 'o-', color='#d62728', label='$1.05\\times$LQR'); ax[0].plot(CUR.ratio, CUR.J125_mm, 's--', color='#1f77b4', label='$1.25\\times$LQR')
ax[0].axvline(1.0, color='k', lw=0.8, ls=':'); ax[0].set_xlabel('$\\tau_{m0}/\\tau_m$ (plant $\\tau_m=60$ ms)'); ax[0].set_ylabel('best admissible $J$ (mm)'); ax[0].legend(frameon=False); ax[0].set_title('(a) E1c: motor-model constant', fontsize=9)
for name, c in (('CL-att', '#1f77b4'), ('CL-Both', '#d62728'), ('CL-Both-matched', '#ff9896'), ('CL-Inner', '#2ca02c')):
    q = A[(A.Config == name) & (A.gamma_o == 2560)].sort_values('tau_m_ms'); ax[1].plot(q.tau_m_ms, q.J_mm, 'o-', color=c, label=name)
ax[1].set_xlabel('plant $\\tau_m$ (ms), no sensor noise'); ax[1].set_ylabel('$J$ (mm), $\\gamma_o=2560$'); ax[1].legend(frameon=False, fontsize=8); ax[1].set_title('(b) E1a: same gain, no noise', fontsize=9)
fig.tight_layout(); fig.savefig(os.path.join(OUT, 'r4_E1_mechanism.pdf')); fig.savefig(os.path.join(OUT, 'r4_E1_mechanism.png'), dpi=160)
json.dump(res, open(os.path.join(OUT, 'E1_key_numbers.json'), 'w'), indent=1, default=float)
print(json.dumps(res, indent=1, default=float)); print(SEL.to_string()); print(CUR.to_string()); print(GAP.round(3).to_string())
