"""Paired effect sizes for E4 (practical margin fixed before computing).
Usage: python3 agent_r4_E4_effects.py <E4_raw.csv> <out_dir>
For each scenario and profile: completed pairs with CL-Both G, paired difference d = other - CL-Both G (mm),
median of d with 95 % percentile bootstrap interval (10000 resamples, seed 2027); 'equivalent' if the interval
lies inside [-1, 1] mm (practical margin)."""
import sys, os, numpy as np, pandas as pd
R = pd.read_csv(sys.argv[1]); OUT = sys.argv[2]; rng = np.random.default_rng(2027); M = 1.0; rows = []
for sc, g in R.groupby('Scenario'):
    a = g[g.Profile == 'CL-Both G'].set_index('Seed')
    for pr in sorted(set(g.Profile) - {'CL-Both G'}):
        b = g[g.Profile == pr].set_index('Seed'); s = a.index.intersection(b.index)
        ok = a.loc[s].Completed.astype(bool) & b.loc[s].Completed.astype(bool)
        d = (b.loc[s].RMSE5_mm - a.loc[s].RMSE5_mm)[ok].values
        bs = np.median(d[rng.integers(0, len(d), (10000, len(d)))], axis=1); lo, hi = np.percentile(bs, [2.5, 97.5])
        rows.append(dict(Scenario=sc, Other=pr, n=len(d), MedDiff=np.median(d), CIlo=lo, CIhi=hi, Equivalent=bool(lo >= -M and hi <= M)))
T = pd.DataFrame(rows); T.to_csv(os.path.join(OUT, 'E4_effects.csv'), index=False); print(T.round(3).to_string())
