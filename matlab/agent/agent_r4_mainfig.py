"""Main comparison figure. Usage: python3 agent_r4_mainfig.py <r4_det_main_check.csv> <E4_raw.csv> <out.pdf>
(a) design cost and (b) Eval6 of the body profiles (deterministic, from agent_r4_tables.py); (c), (d) E4 fresh Monte Carlo RMSE5
of completed runs, S2 + noise and S4 + noise."""
import sys, numpy as np, pandas as pd
import matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
from matplotlib.ticker import LogLocator, LogFormatterMathtext, NullFormatter
plt.rcParams.update({'font.family': 'serif', 'font.size': 9.5, 'axes.titlesize': 9.5, 'axes.labelsize': 9.5, 'xtick.labelsize': 8.5, 'ytick.labelsize': 9, 'legend.fontsize': 8.5})
D = pd.read_csv(sys.argv[1]); R = pd.read_csv(sys.argv[2]); OUT = sys.argv[3]
ORDER = ['LQR', 'MRAC', 'NN-MRAC', 'CL-att G', 'CL-Inner G', 'CL-Both G', 'CL-LPF G', 'GEO-DOB G', 'INDI G', 'INDI-RPM G', 'L1 G']
COL = {'LQR': '#7f7f7f', 'MRAC': '#bcbd22', 'NN-MRAC': '#8c564b', 'CL-att G': '#1f77b4', 'CL-Inner G': '#2ca02c', 'CL-Both G': '#d62728',
       'CL-LPF G': '#ff9896', 'GEO-DOB G': '#9467bd', 'INDI G': '#ff7f0e', 'INDI-RPM G': '#ffbb78', 'L1 G': '#17becf'}
LAB = {k: k.replace('L1 G', '$\\mathcal{L}_1$ G') for k in ORDER}
D['Profile'] = D.Profile.str.replace('$\\mathcal{L}_1$ G', 'L1 G', regex=False); D = D.set_index('Profile')
ORDER = [n for n in ORDER if n in D.index]   # a family without a guard-feasible profile (L1) is omitted
def logax(a):
    a.set_yscale('log'); a.yaxis.set_major_locator(LogLocator(base=10)); a.yaxis.set_major_formatter(LogFormatterMathtext()); a.yaxis.set_minor_formatter(NullFormatter())
fig, ax = plt.subplots(2, 2, figsize=(7.16, 6.4))
for a, f, t in ((ax[0, 0], 'design', '(a) design cost, S2\u2013S4'), (ax[0, 1], 'eval6', '(b) Eval6, S1, S5, S6, S8\u2013S10')):
    v = [float(D.loc[n, f]) if str(D.loc[n, f]) != '--' else np.nan for n in ORDER]
    b = a.bar(range(len(ORDER)), v, color=[COL[n] for n in ORDER])
    for i, x in enumerate(v):
        if np.isfinite(x): a.text(i, x * 1.08, '%.0f' % x, ha='center', va='bottom', fontsize=8)
    logax(a); a.set_ylabel('mean RMSE$_5$ (mm)'); a.set_title(t); a.set_xticks(range(len(ORDER))); a.set_xticklabels([LAB[n] for n in ORDER], rotation=45, ha='right')
    a.set_ylim(top=np.nanmax(v) * 2.2)
for a, sc, t in ((ax[1, 0], 2, '(c) Monte Carlo (E4), S2 + noise'), (ax[1, 1], 4, '(d) Monte Carlo (E4), S4 + noise')):
    data = [R[(R.Scenario == sc) & (R.Profile == n) & R.Completed.astype(bool)].RMSE5_mm.values for n in ORDER]
    bp = a.boxplot(data, patch_artist=True, widths=0.6, flierprops=dict(marker='.', markersize=3))
    for p, n in zip(bp['boxes'], ORDER): p.set_facecolor(COL[n]); p.set_alpha(0.8)
    for m in bp['medians']: m.set_color('k')
    logax(a); a.set_ylabel('RMSE$_5$ (mm)'); a.set_title(t); a.set_xticks(range(1, len(ORDER) + 1)); a.set_xticklabels([LAB[n] for n in ORDER], rotation=45, ha='right')
fig.tight_layout(); fig.savefig(OUT); fig.savefig(OUT.replace('.pdf', '.png'), dpi=150); print('saved', OUT)
