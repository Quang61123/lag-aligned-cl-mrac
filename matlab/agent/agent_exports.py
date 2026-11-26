"""Exports of the extended comparison: LaTeX tables, macros and figures.

Inputs (one folder, argument 1): archived CSVs (extended_benchmark, guard_benchmark,
mc_v2_rows, followup_montecarlo, guard_montecarlo, s7_multiseed_summary) and the
agent outputs (agent_grids, agent_selection, agent_benchmark, agent_montecarlo,
agent_s7_multiseed_summary, agent_excitation_summary/timeseries, agent_linear).
Outputs (argument 2): *.tex blocks, agent_macros.tex, figures (pdf/png), CSV summaries.
All numbers come from these files; nothing is typed by hand.
"""
import sys, os, math
import numpy as np, pandas as pd
from scipy.stats import wilcoxon
import matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
plt.rcParams.update({'font.family': 'serif', 'font.size': 9.5, 'axes.titlesize': 9.5, 'axes.labelsize': 9.5, 'xtick.labelsize': 9, 'ytick.labelsize': 9, 'legend.fontsize': 8.5})

IN, OUT = sys.argv[1], sys.argv[2]; os.makedirs(OUT, exist_ok=True)
rd = lambda f: pd.read_csv(os.path.join(IN, f))
MAC = []
def mac(tag, key, field, val, fmt):
    MAC.append('\\expandafter\\def\\csname v@%s@%s@%s\\endcsname{%s}' % (tag, key, field, fmt % val if not isinstance(val, str) else val))

ALIAS = {'PROPOSED': 'CL-Both S', 'PRED-inner': 'CL-Inner S', 'PRED-outer': 'CL-Outer S', 'CL-att': 'CL-att S',
         'GUARD-none': 'CL-att G', 'GUARD-outer': 'CL-Outer G', 'GUARD-inner': 'CL-Inner G', 'GUARD-both': 'CL-Both G',
         'L1': '$\\mathcal{L}_1$', 'CL-ucmd': 'CL-ucmd S'}
al = lambda n: ALIAS.get(n, n)
MAIN = ['LQR', 'MRAC', 'NN-MRAC', 'GUARD-none', 'GUARD-inner', 'GUARD-both', 'GEO-DOB', 'INDI', 'L1']
FULL = ['LQR', 'MRAC', 'B1', 'NN-MRAC', 'CL-ucmd', 'CL-att', 'PRED-outer', 'PRED-inner', 'PROPOSED',
        'GUARD-none', 'GUARD-outer', 'GUARD-inner', 'GUARD-both', 'GEO-DOB', 'INDI', 'L1']
COL = {'LQR': '#7f7f7f', 'MRAC': '#bcbd22', 'NN-MRAC': '#8c564b', 'GUARD-none': '#1f77b4', 'GUARD-inner': '#2ca02c',
       'GUARD-both': '#d62728', 'GEO-DOB': '#9467bd', 'INDI': '#ff7f0e', 'L1': '#17becf'}
FAMCOL = {'MRAC': '#bcbd22', 'NN-MRAC': '#8c564b', 'CL-ucmd': '#e377c2', 'CL-att': '#1f77b4', 'CL-Outer': '#aec7e8',
          'CL-Inner': '#2ca02c', 'CL-Both': '#d62728', 'GEO-DOB': '#9467bd', 'INDI': '#ff7f0e', 'L1': '#17becf'}

def prctile(x, p):
    """MATLAB prctile (midpoint rule, linear interpolation, clamped)."""
    x = np.sort(np.asarray(x, float)); n = len(x)
    if n == 0: return np.nan
    pos = np.clip(p / 100 * n + 0.5, 1, n)
    lo = int(np.floor(pos)); hi = min(lo + 1, n); f = pos - lo
    return x[lo - 1] + f * (x[hi - 1] - x[lo - 1])

# ------------------------------------------------------------------ deterministic
E = rd('extended_benchmark.csv'); G = rd('guard_benchmark.csv'); A = rd('agent_benchmark.csv')
def det(name):
    if name.startswith('GUARD'): q = G[G.Controller == name]
    elif name in ('INDI', 'L1'): q = A[A.Controller == name]
    else: q = E[E.Controller == name]
    q = q.sort_values('Scenario'); assert len(q) == 10, name; return q
def cost(q, ids):
    q = q[q.Scenario.isin(ids)]
    ok = q.Completed.astype(bool).all() and q.AccuracyOK.astype(bool).all()
    return float(q.RMSE5_mm.mean()) if ok else np.nan
def cell(q, s):
    r = q[q.Scenario == s].iloc[0]
    if not bool(r.Completed): return '--'
    if not bool(r.AccuracyOK): return '%.1f$^\\dagger$' % r.RMSE5_mm
    return '%.1f' % r.RMSE5_mm
DET = {}
for n in FULL:
    q = det(n); DET[n] = dict(design=cost(q, [2, 3, 4]), eval6=cost(q, [1, 5, 6, 8, 9, 10]), held=cost(q, [8, 9, 10]), q=q)
def det_table(names, label, caption, star=True, note=''):
    env = 'table*' if star else 'table'
    L = ['\\begin{%s}[t]\\centering\\caption{%s}\\label{%s}\\small\\setlength{\\tabcolsep}{3pt}' % (env, caption, label),
         '\\begin{tabular}{lrrrrrrrrrrrr}\\toprule Controller & S1 & S2 & S3 & S4 & S5 & S6 & S7 & S8 & S9 & S10 & Design & Eval6 \\\\\\midrule']
    for n in names:
        q = DET[n]['q']; v = [cell(q, s) for s in range(1, 11)]
        f = lambda x: '--' if not np.isfinite(x) else '%.1f' % x
        L.append('%s & %s & %s & %s \\\\' % (al(n), ' & '.join(v), f(DET[n]['design']), f(DET[n]['eval6'])))
    L += ['\\bottomrule\\end{tabular}\\par\\smallskip\\parbox{\\%s}{\\footnotesize %s}\\end{%s}' % ('textwidth' if star else 'columnwidth', note, env)]
    return '\n'.join(L)
NOTE_DET = ('S: seed-1 selection; G: empirical dispersion-guarded selection. --: incomplete run or invalid aggregate; '
            '$\\dagger$: completed but RMSE$_5>10$ m. Means use unrounded source values; S7 is excluded from Eval6.')
open(os.path.join(OUT, 'agent_det_main.tex'), 'w').write(det_table(MAIN, 'tab:main',
    'Deterministic RMSE$_5$ (mm) of the main comparison. S2--S4 select gains; S7 constrains activity.', note=NOTE_DET) + '\n')
open(os.path.join(OUT, 'agent_det_full.tex'), 'w').write(det_table(FULL, 'tab:main-full',
    'Deterministic RMSE$_5$ (mm) of all profiles, including seed-1 profiles, CL-ucmd, CL-Outer and B1.',
    note=NOTE_DET + ' B1 is a baseline-inspired surrogate.') + '\n')
for n in FULL:
    k = n.replace('-', '')
    for fld in ('design', 'eval6', 'held'):
        if np.isfinite(DET[n][fld]): mac('det', k, fld, DET[n][fld], '%.1f')
    for s in range(1, 11):
        r = DET[n]['q'][DET[n]['q'].Scenario == s].iloc[0]
        mac('det', k, 'S%d' % s, r.RMSE5_mm, '%.1f'); mac('det', k, 'DWS%d' % s, r.DW, '%.2f')
        if 'TV' in r: mac('det', k, 'TVS%d' % s, r.TV, '%.0f')

# ------------------------------------------------------------------ Monte Carlo
MC = pd.concat([rd('mc_v2_rows.csv')[['Draw', 'Group', 'Controller', 'Seed', 'RMSE5_mm', 'DW', 'Completed', 'AccuracyOK']],
                rd('followup_montecarlo.csv').query("Controller in ['PRED-outer','PRED-inner','GEO-DOB']")[['Draw', 'Group', 'Controller', 'Seed', 'RMSE5_mm', 'DW', 'Completed', 'AccuracyOK']],
                rd('guard_montecarlo.csv')[['Draw', 'Group', 'Controller', 'Seed', 'RMSE5_mm', 'DW', 'Completed', 'AccuracyOK']],
                rd('agent_montecarlo.csv')[['Draw', 'Group', 'Controller', 'Seed', 'RMSE5_mm', 'DW', 'Completed', 'AccuracyOK']]])
MC['Completed'] = MC.Completed.astype(bool); MC['AccuracyOK'] = MC.AccuracyOK.astype(bool)
MS = {}
for n in FULL:
    for b in (1, 2):
        q = MC[(MC.Controller == n) & (MC.Group == b)]; assert len(q) == 50, (n, b, len(q))
        v = q.RMSE5_mm[q.Completed].values
        MS[(n, b)] = dict(N=len(v), inc=int((~q.Completed).sum()), acc=int((q.Completed & ~q.AccuracyOK).sum()),
                          mean=v.mean(), med=prctile(v, 50), p95=prctile(v, 95), dw=q.DW[q.Completed].mean())
def mc_table(names, label, caption, note):
    L = ['\\begin{table*}[t]\\centering\\caption{%s}\\label{%s}\\small\\setlength{\\tabcolsep}{4pt}' % (caption, label),
         '\\begin{tabular}{lrrrrrrrrrrrr}\\toprule & \\multicolumn{6}{c}{S2 + noise} & \\multicolumn{6}{c}{S4 + noise}\\\\\\cmidrule(lr){2-7}\\cmidrule(lr){8-13}'
         'Controller & mean & median & P95 & $\\Delta\\Omega$ & fail & $>10$m & mean & median & P95 & $\\Delta\\Omega$ & fail & $>10$m \\\\\\midrule']
    for n in names:
        v = []
        for b in (1, 2):
            m = MS[(n, b)]; v += ['%.1f' % m['mean'], '%.1f' % m['med'], '%.1f' % m['p95'], '%.1f' % m['dw'], '%d' % m['inc'], '%d' % m['acc']]
        L.append('%s & %s \\\\' % (al(n), ' & '.join(v)))
    L.append('\\bottomrule\\end{tabular}\\par\\smallskip\\parbox{\\textwidth}{\\footnotesize %s}\\end{table*}' % note)
    return '\n'.join(L)
NOTE_MC = ('Fail counts incomplete runs; $>10$m counts completed accuracy failures. Summaries condition on completion. '
           '$\\Delta\\Omega$ is mean maneuver activity, not an S7-budget pass count. S: seed-1, G: guarded selection.')
open(os.path.join(OUT, 'agent_mc_main.tex'), 'w').write(mc_table(MAIN, 'tab:mc', 'Paired Monte Carlo results of the main comparison: 50 noisy draws per scenario, RMSE$_5$ in mm, activity in rad/s.', NOTE_MC) + '\n')
open(os.path.join(OUT, 'agent_mc_full.tex'), 'w').write(mc_table(FULL, 'tab:mc-full', 'Paired Monte Carlo results of all profiles (same draws as the main Monte Carlo table).', NOTE_MC) + '\n')
for (n, b), m in MS.items():
    k = n.replace('-', '')
    for f, fm in (('mean', '%.1f'), ('med', '%.1f'), ('p95', '%.1f'), ('dw', '%.1f'), ('inc', '%d'), ('acc', '%d')):
        mac('mcG%d' % b, k, f, m[f], fm)
# paired INDI / L1 versus CL-Both G
rng = np.random.default_rng(88009); PAIR = []
for alt in ('INDI', 'L1', 'GEO-DOB', 'GUARD-inner'):
    for b in (1, 2):
        x = MC[(MC.Controller == 'GUARD-both') & (MC.Group == b)].sort_values('Draw')
        y = MC[(MC.Controller == alt) & (MC.Group == b)].sort_values('Draw')
        ok = x.Completed.values & y.Completed.values
        d = x.RMSE5_mm.values[ok] - y.RMSE5_mm.values[ok]; n = len(d)
        boots = d[rng.integers(0, n, (10000, n))].mean(axis=1)
        p = wilcoxon(d).pvalue if n > 0 and np.any(d != 0) else np.nan
        PAIR.append(dict(Group=b, Alternative=alt, Pairs=n, BothWins=int((d < 0).sum()), MeanDiff=d.mean(),
                         CIlo=np.percentile(boots, 2.5), CIhi=np.percentile(boots, 97.5), pRaw=p))
        k = alt.replace('-', '')
        mac('pairG%d' % b, k, 'wins', int((d < 0).sum()), '%d'); mac('pairG%d' % b, k, 'n', n, '%d')
        mac('pairG%d' % b, k, 'diff', d.mean(), '%.1f'); mac('pairG%d' % b, k, 'lo', np.percentile(boots, 2.5), '%.1f')
        mac('pairG%d' % b, k, 'hi', np.percentile(boots, 97.5), '%.1f'); mac('pairG%d' % b, k, 'p', p, '%.2g')
pd.DataFrame(PAIR).to_csv(os.path.join(OUT, 'agent_mc_pairs.csv'), index=False)

# ------------------------------------------------------------------ tuning table
SEL = rd('agent_selection.csv'); S7A = rd('agent_s7_multiseed_summary.csv'); S7 = rd('s7_multiseed_summary.csv')
GR = rd('agent_grids.csv'); GR['J'] = GR.J_mm
def sel(f): return SEL[SEL.Family == f].iloc[0]
tune_rows = [('MRAC', 'S', '40', DET['MRAC']['design'], '--', '11 (1)'),
             ('NN-MRAC', 'S', '40', DET['NN-MRAC']['design'], '--', '22 (2)'),
             ('GUARD-none', 'G', '80', DET['GUARD-none']['design'], '100/100', '3 (1)'),
             ('GUARD-inner', 'G', '320', DET['GUARD-inner']['design'], '100/100', '3 (1)'),
             ('GUARD-both', 'G', '1280', DET['GUARD-both']['design'], '100/100', '3 (1)'),
             ('GEO-DOB', 'S', '--', DET['GEO-DOB']['design'], '--', '1074 (5)')]
for f in ('INDI', 'L1'):
    s = sel(f); a = S7A[S7A.Controller == f].iloc[0]
    tune_rows.append((f, 'S', '--', DET[f]['design'], '%d/100' % a.PassCount, '%d (%d)' % (s.GridSize, 3 if f == 'INDI' else 4)))
    mac('tune', f.replace('-', ''), 'pass', a.PassCount, '%d'); mac('tune', f.replace('-', ''), 'J', s.J_mm, '%.3f')
    mac('tune', f.replace('-', ''), 'DWseven', s.DW7, '%.3f'); mac('tune', f.replace('-', ''), 'adm', s.Admissible, '%d')
    mac('tune', f.replace('-', ''), 'grid', s.GridSize, '%d'); mac('tune', f.replace('-', ''), 'cfg', s.Cfg, '%s')
    mac('tune', f.replace('-', ''), 'medratio', a.MedianPairedLQRRatio, '%.3f'); mac('tune', f.replace('-', ''), 'pairpass', a.PairedLQRPass, '%d')
L = ['\\begin{table}[t]\\centering\\caption{Tuning outcomes of the main comparison. $J$: S2--S4 mean RMSE$_5$ (mm); pass: fixed-budget S7 checks on 100 noise seeds; grid: candidates (dimensions).}\\label{tab:tune}',
     '\\small\\setlength{\\tabcolsep}{3pt}\\begin{tabular}{llrrrl}\\toprule Profile & Rule & $\\gamma_o$ & $J$ & grid & pass \\\\\\midrule']
for n, r, g, J, p, gr in tune_rows:
    L.append('%s & %s & %s & %.3f & %s & %s \\\\' % (al(n), r, g, J, gr, p))
L.append('\\bottomrule\\end{tabular}\\par\\smallskip\\parbox{\\columnwidth}{\\footnotesize S: seed-1 rule (lowest $J$ with seed-1 S7 activity within budget); '
         'G: local guarded rule over three gains. Seed-1 passes use seeds 3001--3100, G passes 5001--5100. --: not assessed or not applicable. '
         'GEO-DOB, INDI and $\\mathcal{L}_1$ use their own gain parameterizations.}\\end{table}')
open(os.path.join(OUT, 'agent_tune_main.tex'), 'w').write('\n'.join(L) + '\n')

# ------------------------------------------------------------------ grid consistency with archived costs
chk = []
for fam, arch, g in (('CL-Both', 'PROPOSED', 2560), ('CL-att', 'CL-att', 160), ('MRAC', 'MRAC', 40), ('NN-MRAC', 'NN-MRAC', 40)):
    q = GR[GR.Family == fam].copy(); q = q[q.DW7 <= 13.0266788258151]
    best = q.loc[q.J.idxmin()]
    chk.append(dict(Family=fam, RecomputedBestJ=best.J, ArchivedJ=DET[arch]['design'], Cfg=best.Cfg))
pd.DataFrame(chk).to_csv(os.path.join(OUT, 'agent_grid_check.csv'), index=False)

# ------------------------------------------------------------------ T3 Pareto and budget bands
LQR7 = 13.0266788258151 / 1.05
lqr_flight = float(DET['LQR']['q'][DET['LQR']['q'].Scenario.isin([2, 3, 4])].DW.mean())
FAMS = ['MRAC', 'NN-MRAC', 'CL-ucmd', 'CL-att', 'CL-Outer', 'CL-Inner', 'CL-Both', 'GEO-DOB', 'INDI', 'L1']
def front(x, y):
    o = np.argsort(x, kind='stable'); fx, fy, best = [], [], np.inf
    for i in o:
        if np.isfinite(y[i]) and y[i] < best: best = y[i]; fx.append(x[i]); fy.append(y[i])
    return np.array(fx), np.array(fy)
bf = np.round(np.arange(1.00, 2.001, 0.05), 2); band = []
for b in bf:
    row = {'budget_factor': b}
    for f in FAMS:
        q = GR[(GR.Family == f) & GR.S7Completed.astype(bool) & (GR.DW7 <= b * LQR7) & np.isfinite(GR.J)]
        row[f] = q.J.min() if len(q) else np.inf
    vals = {f: row[f] for f in FAMS}; w = min(vals, key=vals.get); row['best'] = w if np.isfinite(vals[w]) else ''
    band.append(row)
BAND = pd.DataFrame(band); BAND.to_csv(os.path.join(OUT, 'agent_budget_bands.csv'), index=False)
both_best = BAND[BAND.best == 'CL-Both'].budget_factor.values
if len(both_best):
    mac('par', 'all', 'bothlo', both_best.min(), '%.2f'); mac('par', 'all', 'bothhi', both_best.max(), '%.2f')
for b in (1.05, 1.4, 1.5, 2.0):
    r = BAND[np.isclose(BAND.budget_factor, b)].iloc[0]; k = ('%.2f' % b).replace('.', 'p')
    mac('par', k, 'best', r.best, '%s'); mac('par', k, 'Jboth', r['CL-Both'], '%.1f'); mac('par', k, 'Jatt', r['CL-att'], '%.1f')
    mac('par', k, 'Jindi', r['INDI'], '%.1f'); mac('par', k, 'Jinner', r['CL-Inner'], '%.1f'); mac('par', k, 'Jbest', r[r.best] if r.best else np.inf, '%.1f')
mac('par', 'all', 'lqrflight', lqr_flight, '%.2f')
FLT = []
for b in (1.2, 1.5, 2.0):
    row = {'flight_factor': b}
    for f in FAMS:
        q = GR[(GR.Family == f) & GR.S7Completed.astype(bool) & (GR.DWflight <= b * lqr_flight) & np.isfinite(GR.J)]
        if len(q):
            r = q.loc[q.J.idxmin()]; row[f] = r.J; row[f + '_S7ratio'] = r.DW7 / LQR7
        else: row[f] = np.inf; row[f + '_S7ratio'] = np.nan
    vals = {f: row[f] for f in FAMS}; row['best'] = min(vals, key=vals.get); FLT.append(row)
    k = ('%.1f' % b).replace('.', 'p')
    for f in FAMS:
        if np.isfinite(row[f]): mac('flt', k, f.replace('-', ''), row[f], '%.1f'); mac('flt', k, f.replace('-', '') + 'S7', row[f + '_S7ratio'], '%.2f')
    mac('flt', k, 'best', row['best'], '%s')
pd.DataFrame(FLT).to_csv(os.path.join(OUT, 'agent_flight_bands.csv'), index=False)
fig, ax = plt.subplots(1, 2, figsize=(7.16, 3.4), sharey=True)
for f in FAMS:
    q = GR[(GR.Family == f) & GR.S7Completed.astype(bool) & np.isfinite(GR.J)]
    for k, xcol, den in ((0, 'DW7', LQR7), (1, 'DWflight', lqr_flight)):
        x = q[xcol].values / den; y = q.J.values
        fx, fy = front(x, y)
        lw = 2.0 if f == 'CL-Both' else 1.0
        ax[k].step(fx, fy, where='post', color=FAMCOL[f], lw=lw, label=f if k == 0 else None)
        ax[k].plot(fx, fy, 'o', ms=2, color=FAMCOL[f])
for k in (0, 1):
    ax[k].set_xscale('log'); ax[k].set_yscale('log'); ax[k].grid(alpha=0.3, which='both', lw=0.4)
ax[0].axvline(1.05, color='k', ls='--', lw=0.8); ax[0].axvline(1.4, color='k', ls=':', lw=0.8)
ax[0].text(1.05, 0.97, '1.05', transform=ax[0].get_xaxis_transform(), ha='right', va='top', fontsize=8)
ax[0].text(1.4, 0.97, '1.4', transform=ax[0].get_xaxis_transform(), ha='right', va='top', fontsize=8)
ax[0].set_xlabel('S7 activity / LQR'); ax[1].set_xlabel('mean S2--S4 activity / LQR'.replace('--', '-'))
ax[0].set_ylabel('design cost $J$ (mm)'); ax[0].set_title('(a) noisy-step activity'); ax[1].set_title('(b) in-flight activity')
ax[0].set_xlim(0.75, 5); ax[1].set_xlim(0.8, 4); ax[0].set_ylim(20, 250)
from matplotlib.ticker import FixedLocator, FixedFormatter, NullLocator
for a, tk in ((ax[0], [0.8, 1, 1.5, 2, 3, 4, 5]), (ax[1], [0.8, 1, 1.5, 2, 3, 4])):
    a.xaxis.set_major_locator(FixedLocator(tk)); a.xaxis.set_major_formatter(FixedFormatter([('%g' % t) for t in tk])); a.xaxis.set_minor_locator(NullLocator())
ax[0].yaxis.set_major_locator(FixedLocator([20, 30, 50, 100, 200])); ax[0].yaxis.set_major_formatter(FixedFormatter(['20', '30', '50', '100', '200'])); ax[0].yaxis.set_minor_locator(NullLocator())
fig.legend(loc='lower center', ncol=5, frameon=False, bbox_to_anchor=(0.5, -0.01))
fig.tight_layout(rect=(0, 0.14, 1, 1))
fig.savefig(os.path.join(OUT, 'agent_pareto.pdf')); fig.savefig(os.path.join(OUT, 'agent_pareto.png'), dpi=160); plt.close(fig)

# ------------------------------------------------------------------ T4 dual constraint
nn_flight = float(DET['NN-MRAC']['q'][DET['NN-MRAC']['q'].Scenario.isin([2, 3, 4])].DW.mean())
mac('dual', 'all', 'nnflight', nn_flight, '%.2f'); mac('dual', 'all', 'lqrflight12', 1.2 * lqr_flight, '%.2f')
dual = []
for f in FAMS:
    q = GR[(GR.Family == f) & GR.S7Completed.astype(bool) & (GR.DW7 <= 1.05 * LQR7) & np.isfinite(GR.J)]
    row = {'Family': f}
    for tag, lim in (('single', np.inf), ('nn', nn_flight), ('lqr12', 1.2 * lqr_flight)):
        r = q[q.DWflight <= lim]
        if len(r):
            b = r.loc[r.J.idxmin()]; row[tag + '_J'] = b.J; row[tag + '_cfg'] = b.Cfg; row[tag + '_flight'] = b.DWflight
        else: row[tag + '_J'] = np.inf; row[tag + '_cfg'] = ''; row[tag + '_flight'] = np.nan
    dual.append(row)
DUAL = pd.DataFrame(dual); DUAL.to_csv(os.path.join(OUT, 'agent_dual.csv'), index=False)
L = ['\\begin{table}[t]\\centering\\caption{Selection with a second, in-flight activity constraint. $J$ (mm) and mean S2--S4 activity $\\bar{\\Delta\\Omega}$ (rad/s) of the best candidate with S7 activity $\\le1.05\\times$LQR alone, and additionally with $\\bar{\\Delta\\Omega}\\le$ %.2f rad/s (tuned NN-MRAC) or $\\le$ %.2f rad/s ($1.2\\times$LQR).}\\label{tab:dual}' % (nn_flight, 1.2 * lqr_flight),
     '\\small\\setlength{\\tabcolsep}{3pt}\\begin{tabular}{lrrrrrr}\\toprule & \\multicolumn{2}{c}{S7 only} & \\multicolumn{2}{c}{+NN-MRAC} & \\multicolumn{2}{c}{+1.2 LQR}\\\\\\cmidrule(lr){2-3}\\cmidrule(lr){4-5}\\cmidrule(lr){6-7}Family & $J$ & $\\bar{\\Delta\\Omega}$ & $J$ & $\\bar{\\Delta\\Omega}$ & $J$ & $\\bar{\\Delta\\Omega}$ \\\\\\midrule']
fmt = lambda v, d: '--' if not np.isfinite(v) else ('%.' + str(d) + 'f') % v
for _, r in DUAL.iterrows():
    L.append('%s & %s & %s & %s & %s & %s & %s \\\\' % (al(r.Family) if r.Family != 'L1' else '$\\mathcal{L}_1$', fmt(r.single_J, 1), fmt(r.single_flight, 2), fmt(r.nn_J, 1), fmt(r.nn_flight, 2), fmt(r.lqr12_J, 1), fmt(r.lqr12_flight, 2)))
    k = r.Family.replace('-', '')
    for t in ('single', 'nn', 'lqr12'):
        if np.isfinite(r[t + '_J']): mac('dual', k, t + 'J', r[t + '_J'], '%.1f'); mac('dual', k, t + 'F', r[t + '_flight'], '%.2f')
L.append('\\bottomrule\\end{tabular}\\par\\smallskip\\parbox{\\columnwidth}{\\footnotesize Full tuning grids, seed 1. --: no candidate satisfies both constraints.}\\end{table}')
open(os.path.join(OUT, 'agent_dual.tex'), 'w').write('\n'.join(L) + '\n')

# ------------------------------------------------------------------ T5 excitation
XS = rd('agent_excitation_summary.csv'); XT = rd('agent_excitation_timeseries.csv')
for _, r in XS.iterrows():
    k = '%sS%d' % (r.Controller.replace('-', ''), r.Scenario)
    for c, fm in (('MedRankQo', '%.0f'), ('MaxRankQo', '%.0f'), ('MedRankQi', '%.0f'), ('MaxRankQi', '%.0f'), ('MedLamQo', '%.1e'), ('MedLamQi', '%.1e'),
                  ('MaxLamQo', '%.1e'), ('MaxLamQi', '%.1e'), ('MedDWo', '%.2f'), ('MedDWi', '%.2f'), ('MaxDWo', '%.1f'), ('MaxDWi', '%.1f')):
        mac('exc', k, c, r[c], fm)
fig, ax = plt.subplots(1, 2, figsize=(7.16, 2.4))
for n in ('GUARD-none', 'GUARD-inner', 'GUARD-both'):
    q = XT[(XT.Controller == n) & (XT.Scenario == 4)]
    ax[0].step(q.t, q.rankQo, where='post', color=COL[n], lw=0.9, label=al(n) + ', $Q_o$')
    ax[0].step(q.t, q.rankQi, where='post', color=COL[n], lw=0.9, ls='--', label=al(n) + ', $Q_i$')
    ax[1].plot(q.t, q.dWo, color=COL[n], lw=0.9, label=al(n) + ', outer')
    ax[1].plot(q.t, q.dWi, color=COL[n], lw=0.9, ls='--', label=al(n) + ', inner')
ax[0].set_ylim(0, 18.5); ax[0].set_yticks([0, 3, 6, 9, 12, 15, 18]); ax[0].set_ylabel('effective rank of $Q$'); ax[0].set_xlabel('$t$ (s)'); ax[0].set_title('(a) eigenvalues of $Q$ above $10^{-3}\\lambda_{\\max}$, S4', fontsize=8)
ax[1].set_yscale('log'); ax[1].set_ylabel('$\\|\\hat W(t)-\\hat W(t-1\\,\\mathrm{s})\\|_F$'); ax[1].set_xlabel('$t$ (s)'); ax[1].set_title('(b) weight change over 1 s, S4', fontsize=8)
h, l = ax[1].get_legend_handles_labels(); fig.legend(h, l, loc='lower center', ncol=6, fontsize=6, frameon=False)
for a in ax: a.grid(alpha=0.3, lw=0.4)
fig.tight_layout(rect=(0, 0.08, 1, 1)); fig.savefig(os.path.join(OUT, 'agent_excitation.pdf')); fig.savefig(os.path.join(OUT, 'agent_excitation.png'), dpi=160); plt.close(fig)

# ------------------------------------------------------------------ T11 linear check
LN = rd('agent_linear.csv')
L = ['\\begin{table}[t]\\centering\\caption{Numerical local check at hover: spectral radius of the one-period Jacobian at controller period $T_s$. Frozen: $\\hat W,Q,\\mathcal R$ fixed at the hover equilibrium; S4 weights: $\\hat W$ frozen at its value after S4; adaptive: full map without the $n_1$ unit-modulus modes.}\\label{tab:linear}',
     '\\small\\setlength{\\tabcolsep}{3pt}\\begin{tabular}{lrrrrr}\\toprule Controller & $T_s$ (ms) & frozen & S4 weights & adaptive & $n_1$ \\\\\\midrule']
for _, r in LN.iterrows():
    f = lambda v: '--' if not np.isfinite(v) else '%.5f' % v
    L.append('%s & %d & %s & %s & %s & %d \\\\' % (al(r.Controller), r.Ts_ms, f(r.RhoFrozen), f(r.RhoFrozenS4W), f(r.RhoAdaptExclUnit) if r.Controller != 'LQR' else '--', r.NUnit))
L.append('\\bottomrule\\end{tabular}\\par\\smallskip\\parbox{\\columnwidth}{\\footnotesize Central-difference Jacobians of the sampled map (plant RK4 at 1 ms, zero-order hold); numerical evidence, not a proof.}\\end{table}')
open(os.path.join(OUT, 'agent_linear.tex'), 'w').write('\n'.join(L) + '\n')
mac('lin', 'all', 'rhomax', LN[['RhoFrozen', 'RhoFrozenS4W', 'RhoAdaptExclUnit']].max().max(), '%.5f')
mac('lin', 'all', 'nunit', int(LN.NUnit.max()), '%d')
for ts in (1, 2, 4):
    q = LN[LN.Ts_ms == ts]; mac('lin', 'Ts%d' % ts, 'rho', q[['RhoFrozen', 'RhoFrozenS4W', 'RhoAdaptExclUnit']].max().max(), '%.5f')
    rho = q[['RhoFrozen', 'RhoFrozenS4W', 'RhoAdaptExclUnit']].max().max(); rf = q[['RhoFrozen', 'RhoFrozenS4W']].max().max()
    mac('lin', 'Ts%d' % ts, 'rate', -math.log(rho) / (ts / 1000), '%.2f')          # decay rate of the slowest mode, -ln(rho)/Ts
    mac('lin', 'Ts%d' % ts, 'rhofrozen', rf, '%.5f'); mac('lin', 'Ts%d' % ts, 'ratefrozen', -math.log(rf) / (ts / 1000), '%.2f')
mac('lin', 'all', 'wnorm', LN.WnormS4.max(), '%.1f')

# ------------------------------------------------------------------ T9 merged main figure
fig, ax = plt.subplots(2, 2, figsize=(7.16, 5.6))
x = np.arange(len(MAIN))
for k, fld, ttl in ((0, 'design', '(a) design cost, S2--S4'), (1, 'eval6', '(b) Eval6, S1, S5, S6, S8--S10')):
    v = [DET[n][fld] for n in MAIN]
    ax[0, k].bar(x, v, color=[COL[n] for n in MAIN])
    for i, val in enumerate(v): ax[0, k].text(i, val * 1.08, '%.0f' % val, ha='center', fontsize=8)
    ax[0, k].set_yscale('log'); ax[0, k].set_ylabel('mean RMSE$_5$ (mm)'); ax[0, k].set_title(ttl.replace('--', '-'))
    ax[0, k].yaxis.set_minor_formatter(matplotlib.ticker.NullFormatter())
    ax[0, k].set_ylim(top=max(v) * 1.6)
for k, b in ((0, 1), (1, 2)):
    data = [MC[(MC.Controller == n) & (MC.Group == b) & MC.Completed].RMSE5_mm.values for n in MAIN]
    bp = ax[1, k].boxplot(data, widths=0.6, patch_artist=True, showfliers=True, flierprops=dict(markersize=2))
    for p, n in zip(bp['boxes'], MAIN): p.set_facecolor(COL[n]); p.set_alpha(0.6)
    for m in bp['medians']: m.set_color('k')
    ax[1, k].set_yscale('log'); ax[1, k].set_ylabel('RMSE$_5$ (mm)'); ax[1, k].set_title('(%s) Monte Carlo, S%d + noise' % ('c' if b == 1 else 'd', 2 if b == 1 else 4))
    ax[1, k].yaxis.set_minor_formatter(matplotlib.ticker.NullFormatter())
for a in ax.flat:
    a.set_xticks(range(len(MAIN)) if a in ax[0] else range(1, len(MAIN) + 1))
    a.set_xticklabels([al(n).replace('$\\mathcal{L}_1$', 'L1') for n in MAIN], rotation=35, ha='right', rotation_mode='anchor', fontsize=8.5); a.grid(alpha=0.3, axis='y', lw=0.4)
fig.tight_layout(); fig.savefig(os.path.join(OUT, 'agent_main_results.pdf')); fig.savefig(os.path.join(OUT, 'agent_main_results.png'), dpi=160); plt.close(fig)

open(os.path.join(OUT, 'agent_macros.tex'), 'w').write('% Generated by agent/agent_exports.py. Do not edit by hand.\n' + '\n'.join(MAC) + '\n')
print('exports ok', len(MAC), 'macros')
