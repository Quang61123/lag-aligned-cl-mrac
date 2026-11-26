"""E4 statistics. Usage: python3 agent_r4_E4_stats.py <E4_raw.csv> <out_dir>
Per scenario group and profile: mean/median/P95 RMSE5 over completed runs with RMSE5 <= 10 m, incomplete count,
>10 m count, mean dWrms. Paired two-sided exact sign tests of CL-Both G against each other profile on draws where
both runs completed (ties dropped), Holm correction within each scenario group. P95 uses MATLAB prctile convention."""
import sys, os, json, numpy as np, pandas as pd
from scipy.stats import binomtest
R = pd.read_csv(sys.argv[1]); OUT = sys.argv[2]; os.makedirs(OUT, exist_ok=True)
def mprct(x, p):
    x = np.sort(np.asarray(x, float)); n = len(x)
    if n == 0: return np.nan
    q = 100*(np.arange(1, n+1) - 0.5)/n
    return float(np.interp(p, q, x))
R['ok'] = R.Completed.astype(bool) & (R.RMSE5_mm <= 10000)
rows, tests = [], []
ref = 'CL-Both G'
for sc, g in R.groupby('Scenario'):
    for pr, q in g.groupby('Profile'):
        c = q[q.ok]
        rows.append(dict(Scenario=sc, Profile=pr, N=len(q), Mean=c.RMSE5_mm.mean(), Median=c.RMSE5_mm.median(), P95=mprct(c.RMSE5_mm, 95),
                         Incomplete=int((~q.Completed.astype(bool)).sum()), Over10m=int((q.Completed.astype(bool) & (q.RMSE5_mm > 10000)).sum()),
                         MeanDW=q.DW.mean()))
    a = g[g.Profile == ref].set_index('Seed')
    tt = []
    for pr in sorted(set(g.Profile) - {ref}):
        b = g[g.Profile == pr].set_index('Seed'); s = a.index.intersection(b.index)
        m = a.loc[s].Completed.astype(bool) & b.loc[s].Completed.astype(bool)
        d = (b.loc[s].RMSE5_mm - a.loc[s].RMSE5_mm)[m]; d = d[d != 0]
        wins = int((d > 0).sum()); n = int(len(d))
        p = binomtest(wins, n, 0.5).pvalue if n > 0 else np.nan
        tt.append(dict(Scenario=sc, Other=pr, n=n, RefWins=wins, MeanDiff_mm=float(-(d.mean())) if n else np.nan, p=p))
    # Holm
    ps = np.array([t['p'] for t in tt]); order = np.argsort(ps); m = len(ps); adj = np.empty(m); run = 0
    for k, i in enumerate(order):
        run = max(run, min(1.0, (m - k)*ps[i])); adj[i] = run
    for t, h in zip(tt, adj): t['p_holm'] = h
    tests += tt
S = pd.DataFrame(rows); T = pd.DataFrame(tests)
S.to_csv(os.path.join(OUT, 'E4_summary.csv'), index=False); T.to_csv(os.path.join(OUT, 'E4_signtests.csv'), index=False)
pd.set_option('display.width', 200); print(S.round(3).to_string()); print(T.round(5).to_string())
