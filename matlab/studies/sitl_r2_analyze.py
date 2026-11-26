"""SITL estimate-filter follow-up analysis. Input: r2_scan.csv (from r2_scan.sh)."""
import pandas as pd, numpy as np, sys, json
d = pd.read_csv(sys.argv[1]).set_index('run')
out = {}
rows = []
for s in range(7301, 7311):
    L = d.loc[f'hov_lqr_{s}']
    for e in (0, 20, 50):
        C = d.loc[f'hov_e{e}_{s}']
        rows.append(dict(case='hover', tau_e=e, seed=s, ratio=C.dWrms5 / L.dWrms5, lqr_dw5=L.dWrms5, cl_dw5=C.dWrms5,
                         lqr_to=int(L.to_post), cl_to=int(C.to_post), clean=bool(L.to_post == 0 and C.to_post == 0),
                         lqr_rmse=L.RMSE5_m, cl_rmse=C.RMSE5_m))
s2 = [r for r in d.index if r.startswith('s2_')]
sel = sorted({int(r.split('_')[1][1:]) for r in s2 if r.split('_')[1].startswith('e') and r.split('_')[1] != 'e0'})
for s in range(7301, 7306):
    if f's2_lqr_{s}' not in d.index: continue
    L = d.loc[f's2_lqr_{s}']
    for e in [0] + sel:
        k = f's2_e{e}_{s}'
        if k not in d.index: continue
        C = d.loc[k]
        rows.append(dict(case='S2', tau_e=e, seed=s, ratio=C.dWrms / L.dWrms, lqr_dw5=L.dWrms, cl_dw5=C.dWrms,
                         lqr_to=int(L.to_post), cl_to=int(C.to_post), clean=bool(L.to_post == 0 and C.to_post == 0),
                         lqr_rmse=L.RMSE5_m, cl_rmse=C.RMSE5_m))
T = pd.DataFrame(rows); T.to_csv('sitl_r2_pairs.csv', index=False)
summ = []
for (c, e), x in T.groupby(['case', 'tau_e']):
    cl = x[x.clean]
    summ.append(dict(case=c, tau_e=e, n=len(x), med=x.ratio.median(), max=x.ratio.max(), nle105=int((x.ratio <= 1.05).sum()),
                     meets_all=bool((x.ratio <= 1.05).all()), n_clean=len(cl), med_clean=cl.ratio.median() if len(cl) else np.nan,
                     max_clean=cl.ratio.max() if len(cl) else np.nan, meets_clean=bool((cl.ratio <= 1.05).all()) if len(cl) else None,
                     med_dw_cl=x.cl_dw5.median(), med_dw_lqr=x.lqr_dw5.median(),
                     rmse_cl_mean=1000 * x.cl_rmse.mean(), rmse_lqr_mean=1000 * x.lqr_rmse.mean(),
                     wins=int((x.cl_rmse < x.lqr_rmse).sum()), to_runs=int((x.cl_to > 0).sum())))
S = pd.DataFrame(summ); S.to_csv('sitl_r2_summary.csv', index=False)
pd.set_option('display.width', 250)
print(T.round(3).to_string()); print(S.round(3).to_string())
lq = [d.loc[f'hov_lqr_{s}'] for s in range(7301, 7311)]
print('LQR hover runs with in-flight timeout:', sum(int(x.to_post > 0) for x in lq), '/10')
print('all runs with in-flight timeout:', int((d.to_post > 0).sum()), '/', len(d))
