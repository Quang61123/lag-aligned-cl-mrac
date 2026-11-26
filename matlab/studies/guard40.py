import pandas as pd, numpy as np, sys
U=sys.argv[1] if len(sys.argv)>1 else 'results'   # results directory of the repository
R=pd.read_csv(f'{U}/followup_a/R2_raw.csv'); p=R.tag.str.split('|',expand=True)
R['part']=p[0]; budget=13.0266788258151
G=R[R.part=='G40'].copy(); G['fam']=p[1]; G['cand']=p[2].astype(int); G['sd']=p[3].astype(int)
# archived 20-seed DW
old=[]
rt=pd.read_csv(f'{U}/pipeline/robust_training.csv'); nm={'PRED-none':'CL-att','PRED-outer':'CL-Outer','PRED-inner':'CL-Inner','PRED-both':'CL-Both'}
old.append(pd.DataFrame(dict(fam=rt.Controller.map(nm),cand=rt.go,sd=rt.Seed,DW=rt.DW7,Completed=rt.Completed)))
eg=pd.read_csv(f'{U}/studies/E1/E1g_guard_raw.csv'); old.append(pd.DataFrame(dict(fam='CL-LPF',cand=eg.go,sd=eg.seed,DW=eg.DW,Completed=eg.Completed)))
e3=pd.read_csv(f'{U}/studies/E3/E3_raw_all.csv'); e3=e3[e3.part=='guard']
old.append(pd.DataFrame(dict(fam=e3.cfg,cand=e3.idx,sd=e3.seed,DW=e3.DW,Completed=e3.Completed)))
O=pd.concat(old); O['cand']=O.cand.astype(int)
# reproduction check on 4001/4002
chk=G[G.sd.isin([4001,4002])].merge(O,on=['fam','cand','sd'],suffixes=('','_old'))
print('repro pairs',len(chk),'max |dDW|',(chk.DW-chk.DW_old).abs().max())
N=G[G.sd>=4021][['fam','cand','sd','DW','Completed']]
A=pd.concat([O[['fam','cand','sd','DW','Completed']],N])
def bound(x): return max(x.max(), x.mean()+3*x.std(ddof=1))
rng=np.random.default_rng(4040)
rows=[]
cand_J={}
gc=pd.read_csv(f'{U}/studies/E3/E3_guard_candidates.csv')
for _,r in gc.iterrows(): cand_J[(r.Family,int(r.Idx))]=r.J_mm
for (f,c),x in A.groupby(['fam','cand']):
    x20=x[x.sd<=4020].DW.values; x40=x.DW.values
    assert len(x20)==20 and len(x40)==40,(f,c,len(x20),len(x40))
    b20=bound(pd.Series(x20)); b40=bound(pd.Series(x40))
    bs20=[bound(pd.Series(rng.choice(x20,20))) for _ in range(2000)]
    bs40=[bound(pd.Series(rng.choice(x40,40))) for _ in range(2000)]
    rows.append(dict(Family=f,Cand=c,J_mm=cand_J.get((f,c),np.nan),N40=len(x40),Bound20=b20,SE20=np.std(bs20,ddof=1),Pass20=bool(b20<=budget and x[x.sd<=4020].Completed.all()),
                     Bound40=b40,SE40=np.std(bs40,ddof=1),Pass40=bool(b40<=budget and x.Completed.all()),Max40=x40.max(),Mean40=x40.mean(),SD40=x40.std(ddof=1)))
T=pd.DataFrame(rows)
# composite J: archived guard_selection / predictor grid not loaded -> J ordering for composite: larger gain lower J (archived rule: lowest J among passing = largest passing gain, checked in guard_selection.csv)
T.to_csv('guard40_candidates.csv',index=False)
pd.set_option('display.width',250)
print(T.round(3).to_string())
