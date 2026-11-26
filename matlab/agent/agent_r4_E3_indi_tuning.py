"""E3.3: INDI design cost along each grid dimension through the selected point.
Usage: python3 agent_r4_E3_indi_tuning.py <agent_grids.csv> <out_dir>"""
import sys, os, numpy as np, pandas as pd
import matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
plt.rcParams.update({'font.family': 'serif', 'font.size': 9, 'legend.fontsize': 8, 'xtick.labelsize': 8.5, 'ytick.labelsize': 8.5})
G = pd.read_csv(sys.argv[1]); OUT = sys.argv[2]; os.makedirs(OUT, exist_ok=True)
q = G[G.Family == 'INDI'].copy(); c = q.Cfg.str.strip('[]').str.split(expand=True).astype(float); q['kp'], q['ka'], q['tau'] = c[0], c[1], c[2]
BUD = 13.0266788258151; q['adm'] = q.S7Completed.astype(bool) & (q.DW7 <= BUD) & np.isfinite(q.J_mm)
sel = dict(kp=2.0, ka=0.5, tau=0.2); q.to_csv(os.path.join(OUT, 'E3_indi_grid.csv'), index=False)
fig, ax = plt.subplots(1, 3, figsize=(7.0, 2.5), sharey=True)
for a, (dim, lab) in zip(ax, (('kp', '$\\kappa_p$'), ('ka', '$\\kappa_a$'), ('tau', '$\\tau$ (s)'))):
    oth = [d for d in ('kp', 'ka', 'tau') if d != dim]
    s = q[(q[oth[0]] == sel[oth[0]]) & (q[oth[1]] == sel[oth[1]])].sort_values(dim)
    a.plot(s[dim], s.J_mm.replace(np.inf, np.nan), 'o-', color='#ff7f0e', label='$J$')
    a.plot(s[dim][~s.adm], s.J_mm[~s.adm].replace(np.inf, np.nan), 'x', color='k', ms=7, label='S7 budget violated')
    a.axvline(sel[dim], color='#d62728', ls=':', lw=0.8); a.set_xscale('log'); a.set_xlabel(lab); a.grid(alpha=0.3, lw=0.4)
    for _, r in s.iterrows():
        if np.isfinite(r.J_mm): a.annotate('%.1f' % r.DW7, (r[dim], r.J_mm), textcoords='offset points', xytext=(0, 5), fontsize=8, ha='center')
ax[0].set_ylabel('design cost $J$ (mm)'); ax[0].set_yscale('log'); ax[0].legend(frameon=False, fontsize=8)
fig.suptitle('INDI tuning slices through the selected point (labels: S7 activity in rad/s, budget %.2f)' % BUD, fontsize=9)
fig.tight_layout(); fig.savefig(os.path.join(OUT, 'r4_indi_tuning.pdf')); fig.savefig(os.path.join(OUT, 'r4_indi_tuning.png'), dpi=160)
print(q[(q.ka == 0.5) & (q.tau == 0.2)][['kp', 'J_mm', 'DW7']].sort_values('kp').to_string())
print(q[(q.kp == 2) & (q.tau == 0.2)][['ka', 'J_mm', 'DW7']].sort_values('ka').to_string())
print(q[(q.kp == 2) & (q.ka == 0.5)][['tau', 'J_mm', 'DW7']].sort_values('tau').to_string())
