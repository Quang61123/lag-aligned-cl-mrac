function review_robust_selection()
diary('robust_selection.log');cleanup=onCleanup(@()diary('off'));fprintf('ROBUST START %s\n',char(datetime('now')));
load('gains.mat','P');load('extended_controllers.mat','CC');pg=load('predictor_grid.mat');
signature=validation_source_signature();assert(isequaln(pg.P,P)&&isequal(pg.signature,signature));
if isempty(gcp('nocreate')),parpool('Processes',min(6,feature('numcores')));end
V=CC(8:11);gammas={[40 80 160],[40 80 160],[160 320 640],[640 1280 2560]};
candidates=repmat(V(1),1,12);origin=zeros(12,1);cost=zeros(12,1);idx=0;
for k=1:4
 for g=gammas{k}
  idx=idx+1;candidates(idx)=V(k);candidates(idx).go=g;candidates(idx).gi=10*g;origin(idx)=k;
  cf=[g V(k).lo V(k).kco V(k).lam];j=find(all(pg.cfg==cf,2));assert(isscalar(j));cost(idx)=pg.J(k,j);
 end
end
if ~isfile('robust_training.mat')
rows=cell(240,1);seeds=4001:4020;
parfor n=1:240
 k=mod(n-1,12)+1;j=floor((n-1)/12)+1;
 o=sim_run_comparison(P,candidates(k),scenario_def(7),seeds(j));
 rows{n}=struct('Candidate',k,'Seed',seeds(j),'Controller',candidates(k).name,'go',candidates(k).go,'DW7',o.dWrms,'Completed',o.completed);
end
Tr=struct2table(vertcat(rows{:}));writetable(Tr,'robust_training.csv');save('robust_training.mat','Tr','P','signature','candidates');
else,q=load('robust_training.mat');assert(isequaln(q.P,P)&&isequal(q.signature,signature)&&isequaln(q.candidates,candidates));Tr=q.Tr;end
selected=V;rows={};
for k=1:4
 ids=find(origin==k);score=inf(size(ids));
 for j=1:numel(ids)
  q=Tr(Tr.Candidate==ids(j),:);assert(height(q)==20);
  if all(q.Completed&q.DW7<=P.budget),score(j)=cost(ids(j));end
 end
 [best,j]=min(score);assert(isfinite(best),'No empirically all-seed-feasible local candidate');
 selected(k)=candidates(ids(j));selected(k).name=strrep(selected(k).name,'PRED-','ROBUST-');
 q=Tr(Tr.Candidate==ids(j),:);
 rows(end+1,:)={selected(k).name,selected(k).go,1000*best,max(q.DW7),P.budget};
end
Q=cell2table(rows,'VariableNames',{'Controller','go','J_mm','MaxTrainingDW','Budget'});writetable(Q,'robust_selection.csv');
save('robust_selected_controllers.mat','selected','P','Q','signature');
fprintf('ROBUST SELECTION COMPLETE\n');disp(Q);
if ~isfile('robust_validation.mat')
profiles=[CC(1) selected];seeds=5001:5100;rows=cell(500,1);
parfor n=1:500
 k=mod(n-1,5)+1;j=floor((n-1)/5)+1;
 o=sim_run_comparison(P,profiles(k),scenario_def(7),seeds(j));
 rows{n}=struct('Seed',seeds(j),'Controller',profiles(k).name,'go',profiles(k).go,'DW7',o.dWrms,'Completed',o.completed,'Admissible',o.completed&&o.dWrms<=P.budget);
end
Tv=struct2table(vertcat(rows{:}));writetable(Tv,'robust_validation.csv');save('robust_validation.mat','Tv','P','selected','seeds','signature');
else,q=load('robust_validation.mat');assert(isequaln(q.P,P)&&isequal(q.signature,signature)&&isequaln(q.selected,selected));Tv=q.Tv;end
if ~isfile('robust_benchmark.mat')
rows=cell(40,1);
parfor n=1:40
 k=mod(n-1,4)+1;sc=floor((n-1)/4)+1;S=scenario_def(sc);o=sim_run_comparison(P,selected(k),S,1);m=metrics(o,S);
 rows{n}=struct('Scenario',sc,'Controller',selected(k).name,'go',selected(k).go,'RMSE5_mm',1000*m.RMSE5,'DW',m.DW,'Completed',o.completed,'AccuracyOK',o.completed&&m.RMSE5<=10);
end
Tb=struct2table(vertcat(rows{:}));writetable(Tb,'robust_benchmark.csv');save('robust_benchmark.mat','Tb','P','selected','signature');
end
assert(height(Tv)==500 && height(Tr)==240,'Unexpected robust audit shape');
fprintf('ROBUST COMPLETE %s\n',char(datetime('now')));
end
