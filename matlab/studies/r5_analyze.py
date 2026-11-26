"""Analysis of the measurement-path variant (B2) and INDI-2nd (B4). Inputs: followup_b CSVs, studies/E4/E4_raw.csv, studies/E3/E3_raw_all.csv."""
import pandas as pd, numpy as np, json, sys
U = sys.argv[1] if len(sys.argv) > 1 else 'results'   # results directory of the repository
B = 13.0266788258151
def pct(x, p):
    x = np.sort(np.asarray(x)); n = len(x); pos = min(max(p/100*n + 0.5, 1), n); lo = int(np.floor(pos)); hi = min(lo + 1, n); f = pos - lo
    return x[lo-1] + f*(x[hi-1] - x[lo-1])
E = pd.read_csv(f'{U}/studies/E4/E4_raw.csv')
T3 = pd.read_csv(f'{U}/followup_b/R5_stage3.csv'); T3['part'] = T3.tag.str.split('|').str[0]
ok = lambda x: x.Completed.astype(bool) & (x.RMSE5_mm <= 10000)
def mcrow(x, ref):
    out = {}
    for sc in (2, 4):
        a = x[x.Scenario == sc]; g = a[ok(a)].RMSE5_mm
        m = a.merge(ref[ref.Scenario == sc][['Seed', 'RMSE5_mm', 'Completed']], on='Seed', suffixes=('', '_r'))
        m = m[m.Completed.astype(bool) & m.Completed_r.astype(bool)]; d = m.RMSE5_mm - m.RMSE5_mm_r; d = d[d != 0]
        out[sc] = dict(mean=g.mean(), med=g.median(), p95=pct(g, 95), dw=a.DW.mean(), fail=int((~a.Completed.astype(bool)).sum()),
                       big=int((a.Completed.astype(bool) & (a.RMSE5_mm > 10000)).sum()), dmed=np.median(d), w=int((d > 0).sum()), n=len(d))
    return out
ref = E[E.Profile == 'CL-Both G']
chk = mcrow(E[E.Profile == 'GEO-DOB G'], ref); print('check GEO-DOB', {k: (round(v['dmed'], 1), v['w'], v['n']) for k, v in chk.items()})
m4 = T3[T3.part == 'B4M'].copy(); p = m4.tag.str.split('|', expand=True); m4['Scenario'] = p[3].astype(int); m4['Seed'] = p[4].astype(int)
mc = mcrow(m4, ref)
b = T3[T3.part == 'B4E'].copy(); b['sc'] = b.tag.str.split('|').str[3].astype(int); b = b.set_index('sc')
v = T3[T3.part == 'B4V']; e3 = pd.read_csv(f'{U}/studies/E3/E3_raw_all.csv'); lq = e3[(e3.part == 'val') & (e3.cfg == 'LQR')].set_index('seed').DW
vs = v.tag.str.split('|').str[4].astype(int).values
res = dict(J=b.loc[[2, 3, 4]].RMSE5_mm.mean(), eval6=b.loc[[1, 5, 6, 8, 9, 10]].RMSE5_mm.mean(), S={int(k): float(b.loc[k].RMSE5_mm) for k in range(1, 11)},
           vpass=int((v.Completed.astype(bool) & (v.DW <= B)).sum()), vpair=int((v.DW.values <= 1.05*lq.loc[vs].values).sum()), mc=mc)
gs = pd.read_csv(f'{U}/followup_b/R5_guard_selection.csv'); s1 = pd.read_csv(f'{U}/followup_b/R5_seed1_selection.csv')
res['guard'] = gs.to_dict('records'); res['seed1'] = s1.to_dict('records')
json.dump(res, open('r5_b4.json', 'w'), indent=1, default=float)
print(json.dumps({k: res[k] for k in ('J', 'eval6', 'vpass', 'vpair')}), mc)
