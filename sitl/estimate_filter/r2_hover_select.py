import sys, os, statistics
R = sys.argv[1]
def dw5(n):
    for l in open(os.path.join(R, n, 'log.csv.summary')):
        if l.startswith('dWrms5,'): return float(l.split(',')[1])
med = {}
for e in (20, 50):
    r = [dw5(f'hov_e{e}_{s}') / dw5(f'hov_lqr_{s}') for s in range(7301, 7311)]
    med[e] = statistics.median(r)
print(min(med, key=med.get))
