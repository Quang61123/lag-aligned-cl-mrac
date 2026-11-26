import pandas as pd, numpy as np, sys
U=sys.argv[1] if len(sys.argv)>1 else 'results'   # results directory of the repository
budget=13.0266788258151   # 1.05 x LQR S7 activity (rad/s)
R=pd.read_csv(f'{U}/followup_a/R2_raw.csv'); p=R.tag.str.split('|',expand=True); R['part']=p[0]
# ---- L1
m=R.part.str.startswith('L1'); L=R[m].copy(); L['idx']=p[1][m].astype(int); L['x']=p[2][m].astype(int); L['y']=p[3][m].astype(int)
e3=pd.read_csv(f'{U}/studies/E3/E3_raw_all.csv'); lq=e3[(e3.part=='val')&(e3.cfg=='LQR')].set_index('seed').DW
out={}
for idx in (35,36):
    v=L[(L.part=='L1v')&(L.idx==idx)].set_index('y').sort_index()
    pas=(v.Completed.astype(bool)&(v.DW<=budget)); r=v.DW/lq.loc[v.index]
    b=L[(L.part=='L1b')&(L.idx==idx)].set_index('x').RMSE5_mm
    e6=b.loc[[1,5,6,8,9,10]].mean(); J=b.loc[[2,3,4]].mean()
    e7=L[(L.part=='L1e7')&(L.idx==idx)]
    # Eval6 per noise seed: S1 and S6 deterministic (seed-1 values), S5,S8-10 per seed
    per=[]
    for sd,x in e7.groupby('y'):
        xs=x.set_index('x').RMSE5_mm; per.append((b.loc[1]+b.loc[6]+xs.loc[5]+xs.loc[8]+xs.loc[9]+xs.loc[10])/6)
    e4=L[(L.part=='L1e4')&(L.idx==idx)]
    out[idx]=dict(pass_val=int(pas.sum()),paired_lqr=int((v.DW<=1.05*lq.loc[v.index]).sum()),med_ratio=r.median(),medDW=v.DW.median(),maxDW=v.DW.max(),
                  J=J,eval6=e6,e7mean=np.mean(per),e7sd=np.std(per,ddof=1),allcomplete=bool(L[L.idx==idx].Completed.all()),
                  S10=b.loc[10],S1=b.loc[1])
    for sc in (2,4):
        x=e4[e4.x==sc]; ok=x.Completed.astype(bool)&(x.RMSE5_mm<=10000)
        out[idx].update({f'E4S{sc}_n':int(ok.sum()),f'E4S{sc}_mean':x.RMSE5_mm[ok].mean(),f'E4S{sc}_med':x.RMSE5_mm[ok].median(),f'E4S{sc}_p95':np.percentile(x.RMSE5_mm[ok],95),f'E4S{sc}_DW':x.DW.mean()})
    print(idx,'bench',b.round(1).to_dict())
O=pd.DataFrame(out).T; print(O.round(3).T)
O.to_csv('l1_near_budget.csv')
# compare with E4 archived profiles
E4=pd.read_csv(f'{U}/studies/E4/E4_raw.csv')
ok=E4.Completed.astype(bool)&(E4.RMSE5_mm<=10000)
s=E4[ok].groupby(['Scenario','Profile']).RMSE5_mm.agg(['count','mean','median',lambda v: np.percentile(v,95)]).round(1); print(s)
# paired L1(35) vs CL-Both G / GEO-DOB G on E4
for idx in (35,):
    x=L[(L.part=='L1e4')&(L.idx==idx)][['x','y','RMSE5_mm','Completed']].rename(columns={'x':'Scenario','y':'Seed'})
    for prof in ('CL-Both G','CL-LPF G','GEO-DOB G','INDI G'):
        y=E4[E4.Profile==prof][['Scenario','Seed','RMSE5_mm','Completed']]
        m=x.merge(y,on=['Scenario','Seed'],suffixes=('_L1','_o'))
        for sc in (2,4):
            mm=m[(m.Scenario==sc)&m.Completed_L1.astype(bool)&m.Completed_o.astype(bool)]
            print(f'E4 S{sc} L1({idx}) vs {prof}: n={len(mm)} other better in {(mm.RMSE5_mm_o<mm.RMSE5_mm_L1).sum()} median diff L1-other {np.median(mm.RMSE5_mm_L1-mm.RMSE5_mm_o):.1f}')
# E7 others
print(pd.read_csv(f'{U}/studies/R5/E7_summary.csv').to_string())
