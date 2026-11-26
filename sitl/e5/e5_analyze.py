"""E5 analysis: selection ratios (hover, seeds 7101-7105) and validation summary (seeds 7201-7205).
Usage: python3 e5_analyze.py <runs dir> <out dir>"""
import sys, os, glob, re, numpy as np, pandas as pd
RD, OUT = sys.argv[1:3]; os.makedirs(OUT, exist_ok=True); rows = []
for d in sorted(glob.glob(os.path.join(RD, 'e5[hv]_*'))):
    n = os.path.basename(d); f = os.path.join(d, 'log.csv.summary')
    if not os.path.exists(f): continue
    kv = dict(l.strip().split(',', 1) for l in open(f) if ',' in l)
    m = re.match(r'e5([hv])_(?:(s2|wind|hover)_)?(c0|g\d+)_(\d+)', n)
    ph, case, c, seed = m.groups(); case = case or 'hover'
    to = len(re.findall('TIMEOUT', open(os.path.join(d, 'px4.log'), errors='ignore').read()))
    rows.append(dict(phase='select' if ph == 'h' else 'validate', case=case, ctrl='LQR' if c == 'c0' else 'CL-Both', gain=0 if c == 'c0' else int(c[1:]),
                     seed=int(seed), RMSE5_truth_mm=1000 * float(kv['RMSE5_m']), dWrms=float(kv['dWrms']), dWrms5=float(kv['dWrms5']), TV=float(kv['TV']),
                     cpu_mean_us=float(kv['cpu_mean_us']), timeout_msgs=to))
R = pd.DataFrame(rows); R.to_csv(os.path.join(OUT, 'e5_runs.csv'), index=False)
S = R[R.phase == 'select']; L = S[S.ctrl == 'LQR'].set_index('seed').dWrms5; sel = []
for g, q in S[S.ctrl == 'CL-Both'].groupby('gain'):
    q = q.set_index('seed'); r = (q.dWrms5 / L.reindex(q.index)).dropna()
    sel.append(dict(gain=g, n=len(r), ratio_max=r.max(), ratio_mean=r.mean(), ratio_of_means=q.dWrms5.mean() / L.mean(), passes=bool(len(r) == 5 and r.max() <= 1.05)))
SEL = pd.DataFrame(sel); SEL.to_csv(os.path.join(OUT, 'e5_selection.csv'), index=False); print(SEL.to_string())
ok = SEL[SEL.passes]; print('SELECTED', int(ok.gain.max()) if len(ok) else 'none')
V = R[R.phase == 'validate']
if len(V):
    A = V.groupby(['case', 'ctrl']).agg(RMSE5_mean=('RMSE5_truth_mm', 'mean'), RMSE5_sd=('RMSE5_truth_mm', 'std'), dWrms5_mean=('dWrms5', 'mean'), dWrms_mean=('dWrms', 'mean'), n=('seed', 'count')).reset_index()
    A.to_csv(os.path.join(OUT, 'e5_validation.csv'), index=False); print(A.to_string())
    for case in ('s2', 'wind', 'hover'):
        q = V[V.case == case].pivot_table(index='seed', columns='ctrl', values=['RMSE5_truth_mm', 'dWrms5'])
        if ('RMSE5_truth_mm', 'CL-Both') in q.columns:
            w = int((q[('RMSE5_truth_mm', 'CL-Both')] < q[('RMSE5_truth_mm', 'LQR')]).sum()); rr = (q[('dWrms5', 'CL-Both')] / q[('dWrms5', 'LQR')])
            print(case, 'CL-Both wins', w, 'of', len(q), 'activity ratio max %.3f mean %.3f' % (rr.max(), rr.mean()))
