import csv, sys, math, glob, os
def load(d):
    r=list(csv.DictReader(open(os.path.join(d,'log.csv'))))
    S={}
    for l in open(os.path.join(d,'log.csv.summary')):
        k,v=l.strip().split(','); S[k]=float(v)
    f=lambda k:[float(x[k]) for x in r]
    t=f('t'); P=[f(k) for k in ('px','py','pz')]; D=[f(k) for k in ('pdx','pdy','pdz')]; E=[f(k) for k in ('pex','pey','pez')]
    i5=[i for i,tt in enumerate(t) if tt>5]
    rm=lambda A,B: math.sqrt(sum(sum((A[a][i]-B[a][i])**2 for a in range(3)) for i in i5)/len(i5))
    mx=lambda A,B: max(math.sqrt(sum((A[a][i]-B[a][i])**2 for a in range(3))) for i in i5)
    S['RMSE5_truth']=rm(P,D); S['RMSE5_est']=rm(E,D); S['est_err']=rm(P,E); S['MAXE5_truth']=mx(P,D)
    S['RMSE5_truth_z']=math.sqrt(sum((P[2][i]-D[2][i])**2 for i in i5)/len(i5))
    S['RMSE5_truth_xy']=math.sqrt(sum((P[0][i]-D[0][i])**2+(P[1][i]-D[1][i])**2 for i in i5)/len(i5))
    return S
if __name__=='__main__':
    for d in sys.argv[1:]:
        S=load(d); print(os.path.basename(d), ' '.join(f"{k}={S[k]:.4g}" for k in ['RMSE5_truth','RMSE5_est','est_err','RMSE5_truth_xy','RMSE5_truth_z','MAXE5_truth','dWrms','TV','cpu_mean_us','cpu_p99_us']))
