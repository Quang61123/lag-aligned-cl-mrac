function submission_experiments()
% Separate factorial target ablation + geometric/DOB comparator.
% No held-out scenario or MC draw participates in selection.
load('gains.mat','P','C');signature=validation_source_signature();
geo_signature=sha256_file(fullfile(fileparts(mfilename('fullpath')),'comparison_params.m'));
fresh=table({C.name}',[C.go]',[C.gi]',[C.lo]',[C.kco]',[C.lam]',[C.mu_o]', ...
 'VariableNames',{'Controller','go','gi','lo','kc','lambda','mu'});
writetable(fresh,'fresh_selected_gains.csv');
if ~isfile('archived_selected_gains.csv')
if isfile('../gains.mat')
 old=load('../gains.mat','C');OC=old.C;
 arch=table({OC.name}',[OC.go]',[OC.gi]',[OC.lo]',[OC.kco]',[OC.lam]',[OC.mu_o]', ...
  'VariableNames',fresh.Properties.VariableNames);
else
 arch=fresh;arch{:,2:end}=nan(height(arch),width(arch)-1);
 fprintf('No historical gains available; archive comparison is optional.\n');
end
writetable(arch,'archived_selected_gains.csv');
end
base=C(7);
pool=gcp('nocreate');if isempty(pool),pool=parpool('Processes',min(6,feature('numcores')));end
updateAttachedFiles(pool);
pctRunOnAll('clear ctrl_step geo_dob_step sim_run');
spmd
 probe=base;probe.motmod=0;ss=scenario_def(7);ss.T=.2;
 a=sim_run(P,probe,ss,1);probe.motmod=1;probe.predict_outer=false;probe.predict_inner=false;
 b=sim_run(P,probe,ss,1);endpoint_error=norm(a.p-b.p,'fro');
 assert(endpoint_error==0,'Worker has stale predictor implementation');
end
errs=zeros(1,numel(endpoint_error));for k=1:numel(errs),errs(k)=endpoint_error{k};end
save('worker_endpoint_checks.mat','errs');
fprintf('ALL WORKER ENDPOINT CHECKS PASS\n');
names={'PRED-none','PRED-outer','PRED-inner','PRED-both'};
G=[5 10 20 40 80 160 320 640 1280 2560 5120]; scs=[2 3 4 7];
V=repmat(base,1,4);
for k=1:4
 V(k).name=names{k};V(k).motmod=1;
 V(k).predict_outer=ismember(k,[2 4]);V(k).predict_inner=ismember(k,[3 4]);
end
% Same-gain 2x2 comparison (both composite loops active throughout).
if isfile('same_gain_checkpoint.mat')
 z=load('same_gain_checkpoint.mat');assert(isfield(z,'signature') && isequal(z.signature,signature) && isequaln(z.P,P)&&isequaln(z.V,V));T=z.T;
else
jobs=cartesian_jobs(1:4,1:10)'; fixed=cell(size(jobs,1),1);
parfor n=1:size(jobs,1)
 k=jobs(n,1);s=jobs(n,2);fixed{n}=one(P,V(k),s,1,'same_gain');
end
fprintf('SAME-GAIN COMPLETE\n'); T=struct2table(vertcat(fixed{:}));writetable(T,'predictor_same_gain.csv');save('same_gain_checkpoint.mat','T','P','V','signature');
end
if isfile('predictor_grid.mat')
 z=load('predictor_grid.mat');assert(isfield(z,'signature') && isequal(z.signature,signature) && isequaln(z.P,P)&&isequaln(z.V,V));selected=z.selected;Tb=z.Tb;
else
% Full matched four-dimensional grid from the original protocol.
seedcfg=base;seedcfg.lo=5;cfg=tune_grid(seedcfg);
% None/both targets reuse the freshly computed clean grid, not archived data.
assert(isequal(P.tune.CL_att.cfg,cfg) && isequal(P.tune.PROPOSED.cfg,cfg));
jobs=cartesian_jobs(2:3,1:size(cfg,1))';jr=inf(size(jobs,1),1);act=jr;
parfor n=1:size(jobs,1)
 k=jobs(n,1); cf=cfg(jobs(n,2),:);
 [jr(n),act(n)]=tune_eval(P,V(k),cf,scenario_def(7),[2 3 4],P.budget);
end
fprintf('PREDICTOR GRID COMPLETE\n'); J=[P.tune.CL_att.J';reshape(jr,2,[]);P.tune.PROPOSED.J'];A=[P.tune.CL_att.act';reshape(act,2,[]);P.tune.PROPOSED.act']; selected=V;rows={};
for k=1:4
 [best,idx]=min(J(k,:));assert(isfinite(best),'No admissible predictor candidate');cf=cfg(idx,:);
 selected(k)=apply_cfg(V(k),cf);
 rows(end+1,:)={names{k},cf(1),cf(2),cf(3),cf(4),1e3*best,A(k,idx),P.budget};
end
Tb=cell2table(rows,'VariableNames',{'Controller','go','lo','kc','lambda','J_mm','DW7','Budget'});
writetable(Tb,'predictor_retuning.csv');save('predictor_grid.mat','cfg','J','A','selected','V','P','Tb','signature');
end
% Refine the boundary-limited initial grid on design data only.
[g,t,b,f]=ndgrid([.25 .5 1 2 4],[.02 .05 .1 .2],[0 .5 1],[.02 .05 .1]);
original=[g(:),g(:),t(:),b(:),f(:)];
[g,a,t,b,f]=ndgrid([.25 .5 1 2 4],[.0625 .125 .25 .5 1 2],[.1 .2 .4],[0 .5 1],[.1 .2 .4]);
refined=[g(:),a(:),t(:),b(:),f(:)];
gcfg=unique([original;refined],'rows','stable');
assert(size(gcfg,1)==966,'Unexpected geometric grid size');
if isfile('geometric_dob_design.mat')
 z=load('geometric_dob_design.mat');assert(isfield(z,'signature') && isequal(z.signature,signature) && isequaln(z.P,P) && isequal(z.geo_signature,geo_signature) && isequal(z.gcfg,gcfg));geo=z.geo;Tg=z.Tg;
else
geo=base;geo.name='GEO-DOB';geo.type=4;geo.geo_scale=1;geo.geo_att_scale=1;geo.geo_rate_tau=.02;
jg=inf(size(gcfg,1),1);ag=jg;first=1;
if isfile('initial_geometric_dob_design.mat')
 z=load('initial_geometric_dob_design.mat');
 assert(isequal(z.signature,signature) && isequaln(z.P,P));
 assert(isequal([z.gcfg(:,1),z.gcfg(:,1),z.gcfg(:,2:4)],original));
 jg(1:180)=z.jg;ag(1:180)=z.ag;first=181;
 fprintf('REUSING 180 EXACT INITIAL GEOMETRIC CANDIDATES; EVALUATING 786 REFINEMENT ROWS\n');
end
parfor n=first:size(gcfg,1)
 gn=geo;gn.geo_scale=gcfg(n,1);gn.geo_att_scale=gcfg(n,2);gn.tauf=gcfg(n,3);gn.kr=gcfg(n,4);gn.kri=gn.kr;gn.geo_rate_tau=gcfg(n,5);
 Pn=comparison_params(P,gn);
 on=sim_run(Pn,gn,scenario_def(7),1);ag(n)=on.dWrms;
 if on.completed && ag(n)<=P.budget
  costs=zeros(1,3);ok=true;
  for z=1:3
   ss=scenario_def(z+1);o=sim_run(Pn,gn,ss,1);m=metrics(o,ss);costs(z)=m.RMSE5;ok=ok&&o.completed;
  end
  if ok,jg(n)=mean(costs);end
 end
 if mod(n,100)==0,fprintf('GEOMETRIC REFINEMENT ROW %d PROCESSED\n',n);end
end
fprintf('GEOMETRIC REFINED GRID COMPLETE\n');[bg,ig]=min(jg);assert(isfinite(bg),'No admissible GEO-DOB candidate');
geo.geo_scale=gcfg(ig,1);geo.geo_att_scale=gcfg(ig,2);geo.tauf=gcfg(ig,3);geo.kr=gcfg(ig,4);geo.kri=geo.kr;geo.geo_rate_tau=gcfg(ig,5);
Tg=array2table([gcfg,1e3*jg,ag],'VariableNames',{'PositionScale','AttitudeScale','ObserverTau_s','DOBGain','ReferenceTau_s','J_mm','DW7'});
writetable(Tg,'geometric_dob_grid.csv');save('geometric_dob_design.mat','geo','gcfg','jg','ag','P','Tg','signature','geo_signature');
end
% Final deterministic evaluation includes all original families for context.
CC=C; for k=1:4,CC(k+7)=rmfield(selected(k),{'predict_outer','predict_inner'});end
% Structures need identical fields; attach flags on every element.
for k=1:numel(CC),CC(k).predict_outer=true;CC(k).predict_inner=true;end
for k=1:4,CC(k+7).predict_outer=selected(k).predict_outer;CC(k+7).predict_inner=selected(k).predict_inner;end
for k=1:numel(CC),CC(k).geo_scale=1;CC(k).geo_att_scale=1;CC(k).geo_rate_tau=.02;end
geo.predict_outer=true;geo.predict_inner=true;
CC(end+1)=orderfields(geo,CC);
if isfile('extended_benchmark.mat')
 z=load('extended_benchmark.mat');assert(isfield(z,'signature') && isequal(z.signature,signature) && isequaln(z.P,P)&&isequaln(z.CC,CC) && isequal(z.geo_signature,geo_signature));Te=z.Te;
else
first=1;prior=[];
if isfile('initial_extended_benchmark.mat')
 z=load('initial_extended_benchmark.mat');assert(isequal(z.signature,signature) && isequaln(z.P,P));
 legacy=rmfield(CC(1:11),'geo_att_scale');legacy=orderfields(legacy,z.CC(1:11));
 assert(isequaln(legacy,z.CC(1:11)),'Neural controller changed during geometric refinement');
 prior=z.Te(~strcmp(z.Te.Controller,'GEO-DOB'),:);assert(height(prior)==110);first=12;
end
jobs=cartesian_jobs(first:numel(CC),1:10)';out=cell(size(jobs,1),1);
parfor n=1:size(jobs,1),out{n}=one(P,CC(jobs(n,1)),jobs(n,2),1,'retuned');end
Te=struct2table(vertcat(out{:}));if ~isempty(prior),Te=[prior;Te];end
fprintf('EXTENDED BENCHMARK COMPLETE\n');writetable(Te,'extended_benchmark.csv');save('extended_controllers.mat','CC');save('extended_benchmark.mat','Te','P','CC','signature','geo_signature');
end
% Verify the endpoints after full independent tuning on every scenario.
pairs={'CL-att','PRED-none';'PROPOSED','PRED-both'};endpoint_full=zeros(2,2);
for k=1:2
 aa=sortrows(Te(strcmp(Te.Controller,pairs{k,1}),:),'Scenario');
 bb=sortrows(Te(strcmp(Te.Controller,pairs{k,2}),:),'Scenario');
 endpoint_full(k,:)=[max(abs(aa.RMSE5_mm-bb.RMSE5_mm)),max(abs(aa.DW-bb.DW))];
 assert(all(endpoint_full(k,:)<1e-8),'Retuned endpoint changed the baseline algorithm');
end
save('full_endpoint_checks.mat','endpoint_full');
% All 100 original paired MC draws, not a selected subset.
raw=load('montecarlo_v2.mat','D');D=raw.D;
if isfile('extended_montecarlo.mat')
 z=load('extended_montecarlo.mat');assert(isfield(z,'signature') && isequal(z.signature,signature) && isequaln(z.P,P)&&isequaln(z.CC,CC)&&isequaln(z.D,D) && isequal(z.geo_signature,geo_signature));Tm=z.Tm;
else
idx=[6 7 9 10 11 12];jobs=cartesian_jobs(idx,1:numel(D))';mc=cell(size(jobs,1),1);
parfor n=1:size(jobs,1)
 k=jobs(n,1);d=D(jobs(n,2));Pn=comparison_params(P,CC(k));Pn.tau_m=d.tm;
 o=sim_run(Pn,CC(k),d.S,d.seed);m=metrics(o,d.S);
 mc{n}=struct('Draw',jobs(n,2),'Group',d.b,'Controller',CC(k).name,'Seed',d.seed, ...
  'RMSE5_mm',1000*m.RMSE5,'DW',m.DW,'TV',m.TV,'Completed',o.completed,'AccuracyOK',o.completed&&m.RMSE5<=10);
end
Tm=struct2table(vertcat(mc{:}));writetable(Tm,'extended_montecarlo.csv');save('extended_montecarlo.mat','Tm','CC','D','P','signature','geo_signature');
end
save('submission_experiments.mat','T','Tb','Tg','Te','Tm','CC','D','-v7.3');
submission_statistics(Tm);
submission_plots();
fprintf('EXTENDED EXPERIMENTS COMPLETE\n');
end
function cn=apply_cfg(cn,cf)
cn.go=cf(1);cn.gi=10*cf(1);cn.lo=cf(2);cn.li=5*cf(2);cn.kco=cf(3);cn.kci=cf(3);cn.lam=cf(4);
end
function row=one(P,C,s,seed,phase)
P=comparison_params(P,C);S=scenario_def(s);o=sim_run(P,C,S,seed);m=metrics(o,S);
row=struct('Phase',phase,'Scenario',s,'Controller',C.name,'go',C.go,'gi',C.gi, ...
 'RMSE5_mm',1000*m.RMSE5,'DW',m.DW,'TV',m.TV,'WSAT',m.WSAT,'DHATP',m.DHATP, ...
 'Completed',o.completed,'AccuracyOK',o.completed&&m.RMSE5<=10);
end
