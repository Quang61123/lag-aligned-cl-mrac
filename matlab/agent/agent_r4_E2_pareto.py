"""E2: best design cost per family on a two-dimensional activity-budget grid.
Usage: python3 agent_r4_E2_pareto.py <agent_grids.csv> <extended_benchmark.csv> <out_dir> [E1b_grid.csv]
b7: S7 activity / LQR S7 activity; bm: mean S2-S4 activity / LQR mean S2-S4 activity."""
import sys, os, numpy as np, pandas as pd
import matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
plt.rcParams.update({'font.family': 'serif', 'font.size': 9, 'legend.fontsize': 8, 'xtick.labelsize': 8.5, 'ytick.labelsize': 8.5})
GR = pd.read_csv(sys.argv[1]); E = pd.read_csv(sys.argv[2]); OUT = sys.argv[3]; os.makedirs(OUT, exist_ok=True)
if len(sys.argv) > 4 and os.path.exists(sys.argv[4]):
    L = pd.read_csv(sys.argv[4]); L = L[L.Config == 'CL-LPF']
    GR = pd.concat([GR, pd.DataFrame({'Family': 'CL-LPF', 'Idx': range(1, len(L) + 1), 'Cfg': ['[%g %g]' % (a, b) for a, b in zip(L.tau_ms, L.gamma_o)],
                                      'J_mm': L.J_mm.values, 'DW7': L.DW7.values, 'S7Completed': L.S7Completed.values, 'DWflight': L.DWflight.values})], ignore_index=True)
LQR7 = 13.0266788258151 / 1.05
lqrf = E[(E.Controller == 'LQR') & E.Scenario.isin([2, 3, 4])].DW.mean()
B7 = [1.0, 1.05, 1.15, 1.25, 1.35, 1.5, 2.0]; BM = [1.0, 1.2, 1.5, 2.0, np.inf]
fams = [f for f in ['MRAC', 'NN-MRAC', 'CL-ucmd', 'CL-att', 'CL-Outer', 'CL-Inner', 'CL-Both', 'CL-LPF', 'GEO-DOB', 'INDI', 'L1'] if f in set(GR.Family)]
ok = GR.S7Completed.astype(bool) & np.isfinite(GR.J_mm)
rows = []; win = np.empty((len(BM), len(B7)), dtype=object); Jw = np.full((len(BM), len(B7)), np.nan); Jb = np.full_like(Jw, np.nan); second = np.empty_like(win)
for i, bm in enumerate(BM):
    for j, b7 in enumerate(B7):
        best = {}
        for f in fams:
            q = GR[ok & (GR.Family == f) & (GR.DW7 <= b7 * LQR7) & (GR.DWflight <= bm * lqrf)]
            best[f] = q.J_mm.min() if len(q) else np.inf
            rows.append(dict(b7=b7, bm=bm, Family=f, J_mm=best[f]))
        o = sorted(best, key=best.get); win[i, j] = o[0] if np.isfinite(best[o[0]]) else '--'; Jw[i, j] = best[o[0]]
        second[i, j] = o[1]; Jb[i, j] = best['CL-Both'] if 'CL-Both' in best else np.nan
T = pd.DataFrame(rows); T.to_csv(os.path.join(OUT, 'E2_dual_budget_long.csv'), index=False)
W = pd.DataFrame([[('%s %.1f' % (win[i, j], Jw[i, j])) if np.isfinite(Jw[i, j]) else '--' for j in range(len(B7))] for i in range(len(BM))],
                 index=['bm=%s' % ('inf' if not np.isfinite(b) else b) for b in BM], columns=['b7=%g' % b for b in B7])
W.to_csv(os.path.join(OUT, 'E2_dual_budget_winners.csv'))
col = {'MRAC': '#bcbd22', 'NN-MRAC': '#8c564b', 'CL-ucmd': '#e377c2', 'CL-att': '#1f77b4', 'CL-Outer': '#aec7e8', 'CL-Inner': '#2ca02c',
       'CL-Both': '#d62728', 'CL-LPF': '#ff9896', 'GEO-DOB': '#9467bd', 'INDI': '#ff7f0e', 'L1': '#17becf', '--': '#ffffff'}
fig, ax = plt.subplots(figsize=(7.0, 3.4))
for i in range(len(BM)):
    for j in range(len(B7)):
        w = win[i, j]; ax.add_patch(plt.Rectangle((j, i), 1, 1, color=col.get(w, '#ddd'), alpha=0.55, lw=0))
        txt = '--' if w == '--' else '%s\n%.1f' % (w.replace('GEO-DOB', 'GEO'), Jw[i, j])
        ax.text(j + 0.5, i + 0.5, txt, ha='center', va='center', fontsize=8)
ax.set_xlim(0, len(B7)); ax.set_ylim(0, len(BM)); ax.set_xticks(np.arange(len(B7)) + 0.5); ax.set_xticklabels(['%g' % b for b in B7])
ax.set_yticks(np.arange(len(BM)) + 0.5); ax.set_yticklabels(['%g' % b if np.isfinite(b) else 'none' for b in BM])
ax.set_xlabel('S7 (noise-driven) activity budget / LQR'); ax.set_ylabel('maneuver activity budget / LQR')
ax.set_title('Family with the lowest design cost $J$ (mm) under both budgets', fontsize=9)
fig.tight_layout(); fig.savefig(os.path.join(OUT, 'r4_dual_pareto.pdf')); fig.savefig(os.path.join(OUT, 'r4_dual_pareto.png'), dpi=160)
print(W.to_string())
