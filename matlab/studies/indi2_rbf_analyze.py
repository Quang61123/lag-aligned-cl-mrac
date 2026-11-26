"""Summaries of indi2_rbf_driver: INDI-2nd cut-off extension and composite laws without RBF neurons.
Usage: python indi2_rbf_analyze.py <results dir>   ->  <results>/indi2_rbf/IR_summary.csv, IR_key_numbers.json"""
import sys, json, numpy as np, pandas as pd
U = sys.argv[1] if len(sys.argv) > 1 else 'results'; O = f'{U}/indi2_rbf'
BUD = 13.0266788258151
out = {}
# ---------------- A: cut-off extension
g = pd.read_csv(f'{O}/IR_grid_INDI_2nd.csv'); new = g[g.fc >= 32]
out['A_new_candidates'] = int(len(new)); out['A_new_admissible'] = int(new.adm.sum())
out['A_new_min_DW7'] = float(new.DW7.min()); out['A_old_admissible'] = int(g[g.fc <= 16].adm.sum())
sel = pd.read_csv(f'{O}/IR_seed1_selection.csv'); out['A_selection'] = str(sel[sel.fam == 'INDI-2nd'].cand.iloc[0])
# activity of the selected (kappa_p, kappa_a) pair at every cut-off
S1 = pd.read_csv(f'{O}/IR_stage1.csv'); a = S1[(S1.fam == 'INDI-2nd') & (S1.sc == 7)].copy()
a['pp'] = a.cand.str.rsplit('_', n=1).str[0]; a['fc'] = a.cand.str.rsplit('_', n=1).str[1].astype(float)
out['A_new_DW7_by_fc'] = {str(int(f)): [round(a[a.fc == f].DW.min(), 2), round(a[a.fc == f].DW.max(), 2)] for f in sorted(a.fc.unique())}
# ---------------- B: guarded profiles without RBF neurons
G = pd.read_csv(f'{O}/IR_guard_selection.csv'); T = pd.read_csv(f'{O}/IR_stage3.csv')
E3 = pd.read_csv(f'{U}/studies/E3/E3_raw_all.csv'); lq = E3[(E3.part == 'val') & (E3.cfg == 'LQR')].set_index('seed').DW
E4 = pd.read_csv(f'{U}/studies/E4/E4_raw.csv')
rbf = {'Lin-CL-att': 'CL-att G', 'Lin-CL-Both': 'CL-Both G', 'Lin-CL-LPF': 'CL-LPF G'}
rows = []
for fam, ref in rbf.items():
    x = T[T.fam == fam]; gsel = G[G.fam == fam].iloc[0]
    det = x[x.part == 'E3'].set_index('sc').RMSE5_mm
    v = x[x.part == 'V3'].set_index('seed').DW
    r = dict(profile=fam + ' G', gain=gsel.cand, J=det.loc[[2, 3, 4]].mean(), eval6=det.loc[[1, 5, 6, 8, 9, 10]].mean(),
             S1=det.loc[1], S10=det.loc[10], val_pass=int((v <= BUD).sum()), val_n=int(len(v)),
             paired_lqr_pass=int((v / lq.loc[v.index] <= 1.05).sum()), med_ratio=float((v / lq.loc[v.index]).median()), all_complete=bool(x.Completed.all()))
    for sc in (2, 4):
        m = x[(x.part == 'M3') & (x.sc == sc)].set_index('seed'); c = m[m.Completed.astype(bool)]
        e = E4[(E4.Profile == ref) & (E4.Scenario == sc)].set_index('Seed'); ce = e[e.Completed.astype(bool)]
        k = c.index.intersection(ce.index); d = c.loc[k, 'RMSE5_mm'] - ce.loc[k, 'RMSE5_mm']
        rs = np.random.default_rng(20261126); bs = [np.median(rs.choice(d.values, len(d))) for _ in range(10000)]
        r.update({f'S{sc}_complete': int(len(c)), f'S{sc}_median': float(c.RMSE5_mm.median()), f'S{sc}_p95': float(np.percentile(c.RMSE5_mm, 95)),
                  f'S{sc}_meanDW': float(c.DW.mean()), f'S{sc}_ref_median': float(ce.RMSE5_mm.median()),
                  f'S{sc}_diff_med': float(d.median()), f'S{sc}_diff_lo': float(np.percentile(bs, 2.5)), f'S{sc}_diff_hi': float(np.percentile(bs, 97.5)), f'S{sc}_pairs': int(len(k))})
    rows.append(r)
S = pd.DataFrame(rows); S.to_csv(f'{O}/IR_summary.csv', index=False)
out['B'] = S.round(3).to_dict(orient='records')
json.dump(out, open(f'{O}/IR_key_numbers.json', 'w'), indent=1, default=float)
pd.set_option('display.width', 250); print(json.dumps({k: v for k, v in out.items() if k != 'B'}, indent=1)); print(S.round(2).T.to_string())
