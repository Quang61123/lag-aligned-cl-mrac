function review_improvements()
diary('review_improvements.log');cleanup=onCleanup(@()diary('off'));
fprintf('START %s\n',char(datetime('now')));
load('gains.mat','P','C');load('extended_controllers.mat','CC');
signature=validation_source_signature();
z=load('geometric_dob_design.mat');
assert(isequaln(z.P,P)&&isequal(z.signature,signature),'Prior design source/parameter mismatch');
assert(strcmp(z.geo_signature,sha256_file(which('comparison_params.m'))));
pool=gcp('nocreate');if isempty(pool),pool=parpool('Processes',min(6,feature('numcores')));end
updateAttachedFiles(pool);pctRunOnAll('clear ctrl_step geo_dob_step sim_run comparison_params');
% S7 sensitivity on new seeds; never used to retune.
if ~isfile('s7_multiseed.mat')
V=CC([1 8 9 10 11]);V(2:5)=CC(8:11);
for k=2:5,V(k).go=C(7).go;V(k).gi=C(7).gi;V(k).name=['FIXED-' V(k).name];end
V=[V CC(8:11)];seeds=3001:3100;rows=cell(numel(V)*numel(seeds),1);
parfor n=1:numel(rows)
 k=mod(n-1,numel(V))+1;j=floor((n-1)/numel(V))+1;
 o=sim_run_comparison(P,V(k),scenario_def(7),seeds(j));m=metrics(o,scenario_def(7));
 rows{n}=struct('Seed',seeds(j),'Controller',V(k).name,'go',V(k).go,'DW7',m.DW,'RMSE5_mm',1000*m.RMSE5,'Completed',o.completed,'Budget',P.budget,'Admissible',o.completed&&m.DW<=P.budget);
end
Ts=struct2table(vertcat(rows{:}));writetable(Ts,'s7_multiseed.csv');save('s7_multiseed.mat','Ts','V','P','seeds','signature');
fprintf('S7 MULTISEED PASS: %d runs\n',height(Ts));
else,q=load('s7_multiseed.mat');assert(isequaln(q.P,P)&&isequal(q.signature,signature));Ts=q.Ts;end
% Design-only refinement and boundary checks.
if ~isfile('geo_followup_design.mat')
[g,a,t,f]=ndgrid([.5 1 2],[.25 .5 1],[.1 .2 .4],[.4 .6 .8 1.2 1.6]);
cfg=[g(:) a(:) t(:) ones(numel(g),1) f(:)];
allcfg=z.gcfg;J=z.jg;act=z.ag;
for stage=1:3
 if stage>1
  upper=max(allcfg(:,5));[~,ib]=min(J);
  if allcfg(ib,5)<upper,break;end
  [g,a,t]=ndgrid([.5 1 2],[.25 .5 1],[.1 .2 .4]);cfg=[g(:) a(:) t(:) ones(numel(g),1) repmat(upper*2,numel(g),1)];
 end
 cfg=cfg(~ismember(cfg,allcfg,'rows'),:);nj=inf(size(cfg,1),1);na=nj;
 parfor n=1:size(cfg,1)
  cn=setgeo(z.geo,cfg(n,:));Pn=comparison_params(P,cn);o=sim_run(Pn,cn,scenario_def(7),1);na(n)=o.dWrms;
  if o.completed&&na(n)<=P.budget
   c=zeros(1,3);ok=true;
   for j=1:3,S=scenario_def(j+1);u=sim_run(Pn,cn,S,1);m=metrics(u,S);c(j)=m.RMSE5;ok=ok&&u.completed;end
   if ok,nj(n)=mean(c);end
  end
 end
 allcfg=[allcfg;cfg];J=[J;nj];act=[act;na];
 fprintf('GEO FOLLOWUP STAGE %d: %d total rows, best %.6f mm\n',stage,numel(J),1000*min(J));
 save('geo_followup_progress.mat','allcfg','J','act','stage','P','signature');
end
[best,ib]=min(J);geo=setgeo(z.geo,allcfg(ib,:));
Tg=array2table([allcfg 1000*J act],'VariableNames',{'PositionScale','AttitudeScale','ObserverTau_s','DOBGain','ReferenceTau_s','J_mm','DW7'});
writetable(Tg,'geo_followup_grid.csv');save('geo_followup_design.mat','geo','best','ib','Tg','allcfg','J','act','P','signature');
else,q=load('geo_followup_design.mat');assert(isequaln(q.P,P)&&isequal(q.signature,signature));geo=q.geo;best=q.best;ib=q.ib;allcfg=q.allcfg;end
fprintf('FINAL GEO %s J=%.6f mm\n',mat2str(allcfg(ib,:)),1000*best);
if ~isfile('geo_followup_evaluation.mat')
load('montecarlo_v2.mat','D');rows=cell(110,1);
parfor n=1:110
 if n<=10,S=scenario_def(n);seed=1;group=0;draw=0;sc=n;
 else,draw=n-10;d=D(draw);S=d.S;seed=d.seed;group=d.b;sc=[2 4];sc=sc(group);end
 Pn=comparison_params(P,geo);if n>10,Pn.tau_m=D(n-10).tm;end
 o=sim_run(Pn,geo,S,seed);m=metrics(o,S);
 rows{n}=struct('Draw',draw,'Group',group,'Scenario',sc,'Controller','GEO-DOB','Seed',seed,'RMSE5_mm',1000*m.RMSE5,'DW',m.DW,'TV',m.TV,'Completed',o.completed,'AccuracyOK',o.completed&&m.RMSE5<=10);
end
Tgeo=struct2table(vertcat(rows{:}));writetable(Tgeo,'geo_followup_evaluation.csv');save('geo_followup_evaluation.mat','Tgeo','geo','P','D','signature');
else,q=load('geo_followup_evaluation.mat');assert(isequaln(q.P,P)&&isequaln(q.geo,geo)&&isequal(q.signature,signature));Tgeo=q.Tgeo;end
load('extended_montecarlo.mat','Tm');Tm=Tm(~strcmp(Tm.Controller,'GEO-DOB'),:);
Tm=[Tm;Tgeo(Tgeo.Group>0,Tm.Properties.VariableNames)];
writetable(Tm,'followup_montecarlo.csv');save('followup_montecarlo.mat','Tm','geo','P','signature');
submission_statistics(Tm);
review_bootstrap(Tm);
fprintf('COMPLETE %s\n',char(datetime('now')));
end
function c=setgeo(c,r)
c.geo_scale=r(1);c.geo_att_scale=r(2);c.tauf=r(3);c.kr=r(4);c.kri=r(4);c.geo_rate_tau=r(5);
end
