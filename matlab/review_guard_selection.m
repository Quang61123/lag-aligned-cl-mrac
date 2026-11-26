function review_guard_selection()
diary('guard_selection.log');cleanup=onCleanup(@()diary('off'));fprintf('GUARD START %s\n',char(datetime('now')));
load('gains.mat','P');pg=load('predictor_grid.mat');q=load('robust_training.mat');Tr=q.Tr;candidates=q.candidates;
signature=validation_source_signature();assert(isequal(q.signature,signature)&&isequaln(q.P,P)&&isequal(pg.signature,signature));
assert(isfile('guard_rule_frozen.json'),'Guard rule must be recorded before validation');
selected=candidates([1 4 7 10]);rows={};
for k=1:4
 ids=(k-1)*3+(1:3);score=inf(1,3);bounds=score;
 for j=1:3
  n=ids(j);z=Tr(Tr.Candidate==n,:);assert(height(z)==20);
  bounds(j)=max(max(z.DW7),mean(z.DW7)+3*std(z.DW7));
  cn=candidates(n);cf=[cn.go cn.lo cn.kco cn.lam];ii=find(all(pg.cfg==cf,2));assert(isscalar(ii));
  if all(z.Completed)&&bounds(j)<=P.budget,score(j)=pg.J(k,ii);end
 end
 [best,j]=min(score);assert(isfinite(best),'No guard-feasible candidate');
 selected(k)=candidates(ids(j));selected(k).name=strrep(selected(k).name,'PRED-','GUARD-');
 rows(end+1,:)={selected(k).name,selected(k).go,1000*best,bounds(j),P.budget};
end
Q=cell2table(rows,'VariableNames',{'Controller','go','J_mm','TrainingBound','Budget'});
writetable(Q,'guard_selection.csv');save('guard_selected_controllers.mat','selected','P','Q','signature');disp(Q);
if isempty(gcp('nocreate')),parpool('Processes',min(6,feature('numcores')));end
if ~isfile('guard_validation.mat')
seeds=5001:5100;rows=cell(400,1);
parfor n=1:400
 k=mod(n-1,4)+1;j=floor((n-1)/4)+1;
 o=sim_run_comparison(P,selected(k),scenario_def(7),seeds(j));
 rows{n}=struct('Seed',seeds(j),'Controller',selected(k).name,'go',selected(k).go,'DW7',o.dWrms,'Completed',o.completed,'Admissible',o.completed&&o.dWrms<=P.budget);
end
Tv=struct2table(vertcat(rows{:}));writetable(Tv,'guard_validation.csv');save('guard_validation.mat','Tv','P','selected','signature');
else,q=load('guard_validation.mat');assert(isequaln(q.P,P)&&isequaln(q.selected,selected)&&isequal(q.signature,signature));Tv=q.Tv;end
if ~isfile('guard_benchmark.mat')
rows=cell(40,1);
parfor n=1:40
 k=mod(n-1,4)+1;sc=floor((n-1)/4)+1;S=scenario_def(sc);o=sim_run_comparison(P,selected(k),S,1);m=metrics(o,S);
 rows{n}=struct('Scenario',sc,'Controller',selected(k).name,'go',selected(k).go,'RMSE5_mm',1000*m.RMSE5,'DW',m.DW,'Completed',o.completed,'AccuracyOK',o.completed&&m.RMSE5<=10);
end
Tb=struct2table(vertcat(rows{:}));writetable(Tb,'guard_benchmark.csv');save('guard_benchmark.mat','Tb','P','selected','signature');
else,q=load('guard_benchmark.mat');assert(isequaln(q.P,P)&&isequaln(q.selected,selected)&&isequal(q.signature,signature));Tb=q.Tb;end
assert(height(Tv)==400&&height(Tb)==40);fprintf('GUARD COMPLETE %s\n',char(datetime('now')));
end
