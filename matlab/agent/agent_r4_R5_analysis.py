"""Analysis of the additional runs (E6, E7, E2 addendum). Usage:
python3 agent_r4_R5_analysis.py <R5_raw.csv> <r4_det_main_long.csv> <agent_grids.csv> <E1_key_numbers.json> <out_dir>"""
import sys, os, json, numpy as np, pandas as pd
R = pd.read_csv(sys.argv[1]); DL = pd.read_csv(sys.argv[2]); GR = pd.read_csv(sys.argv[3]); K = json.load(open(sys.argv[4])); OUT = sys.argv[5]
os.makedirs(OUT, exist_ok=True); BUD = 13.0266788258151; res = {}
# ---- E6
e = R[R.part == 'E6'].copy(); e['tauf'] = e.cfg.astype(float); e['go'] = e.x; e['sc'] = e.y.astype(int); rows = []
for (tf, go), q in e.groupby(['tauf', 'go']):
    d = q[q.sc.isin([2, 3, 4])]; s7 = q[q.sc == 7]
    if len(d) < 3 or len(s7) != 1: continue
    J = d.RMSE5_mm.mean() if d.Completed.astype(bool).all() and (d.RMSE5_mm <= 10000).all() else np.inf
    rows.append(dict(tauf_ms=tf, gamma_o=go, J_mm=J, DW7=s7.DW.iloc[0], S7Completed=bool(s7.Completed.iloc[0])))
G6 = pd.DataFrame(rows).sort_values(['tauf_ms', 'gamma_o']); G6.to_csv(os.path.join(OUT, 'E6_grid.csv'), index=False)
adm = G6[G6.S7Completed & np.isfinite(G6.J_mm) & (G6.DW7 <= BUD)]
best = adm.loc[adm.groupby('tauf_ms').J_mm.idxmin()]; best.to_csv(os.path.join(OUT, 'E6_best.csv'), index=False)
att = GR[GR.Family == 'CL-att'].copy(); c = att.Cfg.str.strip('[]').str.split(expand=True).astype(float)
att = att[(c[1] == 0) & (c[2] == 0.25) & (c[3] == 2)]; att['go'] = c[0][att.index]
xc = G6[G6.tauf_ms == 50].merge(att[['go', 'J_mm']], left_on='gamma_o', right_on='go', suffixes=('_now', '_arch'))
res['E6_crosscheck_maxdiff_mm'] = float(np.max(np.abs(xc.J_mm_now - xc.J_mm_arch))) if len(xc) else None
b = best[best.tauf_ms != 50]; i = b.J_mm.idxmin()
res['E6_Jsym'] = float(b.loc[i].J_mm); res['E6_Jsym_tauf'] = float(b.loc[i].tauf_ms); res['E6_Jsym_go'] = float(b.loc[i].gamma_o)
res['E6_J_LPF'] = K['E1b_J105']['CL-LPF']; res['E6_J_att50'] = K['E1b_J105']['CL-att']
res['E6_decision'] = 'symmetric filtering suffices' if res['E6_Jsym'] <= res['E6_J_LPF'] + 2 else 'input-only (lag-aligning) filtering required'
res['E6_best_per_tauf'] = {str(int(r.tauf_ms)): dict(J=round(r.J_mm, 2), go=int(r.gamma_o), DW7=round(r.DW7, 3)) for _, r in best.iterrows()}
# ---- E7
q = R[R.part == 'E7'].copy(); q['Profile'] = q.cfg; q['sc'] = q.x.astype(int); q['seed'] = q.y.astype(int)
det = DL[DL.Scenario.isin([1, 6])].copy(); det['Profile'] = det.Profile.str.replace('$\\mathcal{L}_1$ G', 'L1 G', regex=False)
rows = []
for (pr, sd), w in q.groupby(['Profile', 'seed']):
    ok = w.Completed.astype(bool) & (w.RMSE5_mm <= 10000)
    d = det[det.Profile == pr]; vals = list(w.RMSE5_mm[ok]) + list(d.RMSE5_mm)
    rows.append(dict(Profile=pr, seed=sd, Eval6=np.mean(vals) if ok.all() and len(vals) == 6 else np.nan, Incomplete=int((~w.Completed.astype(bool)).sum()),
                     Over10m=int((w.Completed.astype(bool) & (w.RMSE5_mm > 10000)).sum()), S10=w[w.sc == 10].RMSE5_mm.iloc[0]))
E7 = pd.DataFrame(rows); E7.to_csv(os.path.join(OUT, 'E7_per_seed.csv'), index=False)
win = E7.loc[E7.dropna(subset=['Eval6']).groupby('seed').Eval6.idxmin()].Profile.value_counts()
S = E7.groupby('Profile').agg(Eval6_mean=('Eval6', 'mean'), Eval6_sd=('Eval6', 'std'), Eval6_min=('Eval6', 'min'), Eval6_max=('Eval6', 'max'),
                               valid=('Eval6', lambda x: int(x.notna().sum())), Incomplete=('Incomplete', 'sum'), Over10m=('Over10m', 'sum')).reset_index()
S['best_count'] = S.Profile.map(win).fillna(0).astype(int); S = S.sort_values('Eval6_mean'); S.to_csv(os.path.join(OUT, 'E7_summary.csv'), index=False)
# ---- E2 addendum
a = R[(R.part == 'E2')]
if len(a): res['E2_CLLPF'] = dict(DW=float(a.DW.iloc[0]), RMSdLPF=float(a.RMSdLPF.iloc[0]), TV250=float(a.TV250.iloc[0]))
json.dump(res, open(os.path.join(OUT, 'R5_key_numbers.json'), 'w'), indent=1, default=float)
print(json.dumps(res, indent=1, default=float)); print(G6.to_string()); print(S.round(2).to_string())
