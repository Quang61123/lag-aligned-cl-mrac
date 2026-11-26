"""E2: command spectra (S7, seed 1) and sampling-rate-independent activity.
Usage: python3 agent_r4_E2_spectra.py <E2 dir> <out_dir>"""
import sys, os, glob, numpy as np, pandas as pd
from scipy.signal import welch
from scipy.stats import spearmanr
import matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
plt.rcParams.update({'font.family': 'serif', 'font.size': 9, 'legend.fontsize': 8, 'xtick.labelsize': 8.5, 'ytick.labelsize': 8.5})
D, OUT = sys.argv[1], sys.argv[2]; os.makedirs(OUT, exist_ok=True)
A = pd.read_csv(os.path.join(D, 'E2_activity.csv'))
fs = 1000.0; fc = 1 / (2 * np.pi * 0.02); rows = []; spec = {}
for f in sorted(glob.glob(os.path.join(D, 'E2_Wc_*.csv'))):
    name = os.path.basename(f)[6:-4]; W = np.loadtxt(f, delimiter=','); W = W[int(5 * fs):]       # drop the first 5 s (transient)
    P = 0; 
    for k in range(4):
        fr, p = welch(W[:, k] - W[:, k].mean(), fs=fs, nperseg=2048); P = P + p / 4
    tot = np.trapezoid(P, fr); above = np.trapezoid(P[fr >= fc], fr[fr >= fc]); a50 = np.trapezoid(P[fr >= 50], fr[fr >= 50])
    spec[name] = (fr, P); rows.append(dict(key=name, var_total=tot, frac_above_fc=above / tot, frac_above_50Hz=a50 / tot, rms_above_fc=np.sqrt(above), rms_above_50=np.sqrt(a50)))
S = pd.DataFrame(rows)
keymap = {'LQR': 'LQR', 'MRAC': 'MRAC', 'NNMRAC': 'NN-MRAC', 'CLatt_G': 'CL-att G', 'CLInner_G': 'CL-Inner G', 'CLBoth_G': 'CL-Both G', 'GEODOB': 'GEO-DOB', 'INDI': 'INDI', 'L1': 'L1'}
S['Profile'] = S.key.map(keymap); M = A.merge(S, on='Profile')
M = M[['Profile', 'DW', 'TV', 'TV250', 'RMSdLPF', 'frac_above_fc', 'frac_above_50Hz', 'rms_above_fc', 'rms_above_50']]
L = M[M.Profile == 'LQR'].iloc[0]
for c in ('DW', 'TV', 'TV250', 'RMSdLPF', 'rms_above_fc', 'rms_above_50'): M[c + '_ratio'] = M[c] / L[c]
M.to_csv(os.path.join(OUT, 'E2_activity_metrics.csv'), index=False)
rk = {c: M.set_index('Profile')[c].rank().astype(int).to_dict() for c in ('DW', 'TV250', 'RMSdLPF', 'rms_above_fc')}
corr = {c: spearmanr(M.DW, M[c]).correlation for c in ('TV', 'TV250', 'RMSdLPF', 'rms_above_fc', 'rms_above_50')}
pd.DataFrame(rk).to_csv(os.path.join(OUT, 'E2_activity_ranks.csv')); pd.Series(corr).to_csv(os.path.join(OUT, 'E2_activity_spearman.csv'))
fig, ax = plt.subplots(figsize=(3.5, 2.6))
for name, c in (('LQR', '#7f7f7f'), ('CLatt_G', '#1f77b4'), ('CLBoth_G', '#d62728'), ('INDI', '#ff7f0e')):
    fr, P = spec[name]; ax.loglog(fr[1:], P[1:], color=c, lw=0.9, label=keymap[name])
ax.axvline(fc, color='k', ls='--', lw=0.7); ax.axvline(50, color='k', ls=':', lw=0.7)
ax.set_xlabel('frequency (Hz)'); ax.set_ylabel('PSD of $\\Omega_c$ ((rad/s)$^2$/Hz)'); ax.legend(frameon=False, fontsize=8); ax.set_title('S7 rotor-command spectra', fontsize=9)
fig.tight_layout(); fig.savefig(os.path.join(OUT, 'r4_E2_psd.pdf')); fig.savefig(os.path.join(OUT, 'r4_E2_psd.png'), dpi=160)
print(M.round(4).to_string()); print(pd.DataFrame(rk).to_string()); print(corr)
