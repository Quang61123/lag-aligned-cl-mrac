function agent_stage_refine(name,X)
%AGENT_STAGE_REFINE  Local grid refinement of one family when the selected candidate
%   lies on a grid edge (same rule as the GEO-DOB refinement). New unique rows X are
%   evaluated on S2, S3, S4 and S7 (seed 1) and appended to agent_grids.mat/.csv.
diary('agent_stage_refine.log'); cl=onCleanup(@()diary('off'));
z=load('agent_grids.mat'); T=z.T; F=z.F; P=z.P; f=find(strcmp({F.name},name));
X=setdiff(round(X,9),round(F(f).cfg,9),'rows','stable'); n0=size(F(f).cfg,1);
fprintf('REFINE %s: %d new candidates %s\n',name,size(X,1),char(datetime('now')));
if isempty(X), return; end
sc=[2 3 4 7]; [a,b]=ndgrid(1:size(X,1),1:4); jobs=[a(:) b(:)]; R=nan(size(jobs,1),3); C0=F(f).C; kind=F(f).kind;
parfor n=1:size(jobs,1)
 C=agent_apply_cfg(C0,kind,X(jobs(n,1),:)); S=scenario_def(sc(jobs(n,2)));
 o=sim_run_comparison(P,C,S,1); m=metrics(o,S); R(n,:)=[m.RMSE5,o.dWrms,double(o.completed)];
end
rows={};
for i=1:size(X,1)
 k=find(jobs(:,1)==i); r=R(k,:); done=all(r(1:3,3)==1)&&all(r(1:3,1)<=10); J=inf; if done, J=mean(r(1:3,1)); end
 rows(end+1,:)={name,n0+i,mat2str(X(i,:)),1000*J,r(4,2),r(4,3)==1,mean(r(1:3,2)),r(1,2),r(2,2),r(3,2),1000*r(1,1),1000*r(2,1),1000*r(3,1)}; %#ok<AGROW>
end
Tn=cell2table(rows,'VariableNames',T.Properties.VariableNames); T=[T;Tn]; F(f).cfg=[F(f).cfg;X];
writetable(T,'agent_grids.csv'); save('agent_grids.mat','T','F','P');
log=Tn; log.Refinement=repmat({char(datetime('now'))},height(Tn),1);
if isfile('agent_refinements.csv'), log=[readtable('agent_refinements.csv','Delimiter',',');log]; end %#ok<AGROW>
writetable(log,'agent_refinements.csv');
fprintf('REFINE %s COMPLETE %s\n',name,char(datetime('now')));
end
