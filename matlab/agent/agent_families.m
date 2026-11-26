function F=agent_families(A)
%AGENT_FAMILIES  Controller families and their finite tuning grids (T1-T4).
%   A: folder with gains.mat, extended_controllers.mat, predictor_grid.mat,
%   geometric_dob_grid.csv, geo_followup_grid.csv.
%   Each family: name, base configuration C, grid cfg (rows), column names,
%   and the rule that maps a row onto C (agent_apply_cfg).
g=load(fullfile(A,'gains.mat'),'P','C'); e=load(fullfile(A,'extended_controllers.mat'),'CC');
pg=load(fullfile(A,'predictor_grid.mat'),'cfg'); CC=e.CC; byname=@(n) CC(strcmp({CC.name},n));
F=struct('name',{},'C',{},'cfg',{},'cols',{},'kind',{});
gc={'go','lo','kc','lam'};
F(end+1)=struct('name','MRAC','C',g.C(2),'cfg',g.P.tune.MRAC.cfg,'cols',{gc},'kind','mrac');
F(end+1)=struct('name','NN-MRAC','C',g.C(4),'cfg',g.P.tune.NN_MRAC.cfg,'cols',{gc},'kind','mrac');
F(end+1)=struct('name','CL-ucmd','C',g.C(5),'cfg',g.P.tune.CL_ucmd.cfg,'cols',{gc},'kind','mrac');
pn={'PRED-none','PRED-outer','PRED-inner','PRED-both'}; dn={'CL-att','CL-Outer','CL-Inner','CL-Both'};
for k=1:4, F(end+1)=struct('name',dn{k},'C',byname(pn{k}),'cfg',pg.cfg,'cols',{gc},'kind','mrac'); end %#ok<AGROW>
G1=readtable(fullfile(A,'geometric_dob_grid.csv')); gcols={'PositionScale','AttitudeScale','ObserverTau_s','DOBGain','ReferenceTau_s'};
X=G1{:,gcols};
if isfile(fullfile(A,'geo_followup_grid.csv'))
    G2=readtable(fullfile(A,'geo_followup_grid.csv'));
    if all(ismember(gcols,G2.Properties.VariableNames)), X=[X;G2{:,gcols}]; end
end
X=unique(round(X,9),'rows','stable');
F(end+1)=struct('name','GEO-DOB','C',byname('GEO-DOB'),'cfg',X,'cols',{{'pos','att','otau','gain','rtau'}},'kind','geo');
base=byname('GEO-DOB');
Ci=base; Ci.name='INDI'; Ci.type=5; Ci.indi_po=1; Ci.indi_pi=1;
[a,b,c]=ndgrid([0.5 1 2 4],[0.25 0.5 1 2],[0.01 0.02 0.05 0.1 0.2]);
F(end+1)=struct('name','INDI','C',Ci,'cfg',[a(:) b(:) c(:)],'cols',{{'po','pi','tauf'}},'kind','indi');
Cl=base; Cl.name='L1'; Cl.type=6; Cl.l1_as=10; Cl.l1_wo=5; Cl.l1_wi=20; Cl.l1_scale=1;
[a,b,c,d]=ndgrid([10 40],[2 5 10 20],[10 20 50 100],[0.5 1 2]);
F(end+1)=struct('name','L1','C',Cl,'cfg',[a(:) b(:) c(:) d(:)],'cols',{{'as','wo','wi','scale'}},'kind','l1');
end
