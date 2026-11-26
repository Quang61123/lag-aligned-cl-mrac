function agent_stage_grids()
%AGENT_STAGE_GRIDS  Every grid candidate of every family on S2, S3, S4 and S7 (seed 1).
%   Records the design cost J (mean RMSE5 over S2-S4) for ALL candidates, the S7
%   activity and the in-flight activity of S2-S4 (Pareto study T3, dual-constraint
%   selection T4, INDI/L1 tuning T1/T2).  Output: agent_grids.mat / agent_grids.csv.
A=pwd; diary('agent_stage_grids.log'); cl=onCleanup(@()diary('off'));
fprintf('GRIDS START %s\n',char(datetime('now')));
g=load('gains.mat','P'); P=g.P; F=agent_families(A);
jobs=zeros(0,3); sc=[2 3 4 7];
for f=1:numel(F), n=size(F(f).cfg,1); [a,b]=ndgrid(1:n,1:4); jobs=[jobs; f*ones(numel(a),1) a(:) b(:)]; end %#ok<AGROW>
fprintf('%d families, %d jobs\n',numel(F),size(jobs,1));
R=nan(size(jobs,1),3);  % RMSE5, dWrms, completed
q=parallel.pool.DataQueue; afterEach(q,@(n) progress(n,size(jobs,1)));
parfor n=1:size(jobs,1)
    f=jobs(n,1); C=agent_apply_cfg(F(f).C,F(f).kind,F(f).cfg(jobs(n,2),:)); S=scenario_def(sc(jobs(n,3)));
    o=sim_run_comparison(P,C,S,1); m=metrics(o,S);
    R(n,:)=[m.RMSE5, o.dWrms, double(o.completed)]; send(q,n);
end
save('agent_grids_raw.mat','R','jobs','F','P');
rows={};
for f=1:numel(F)
    for i=1:size(F(f).cfg,1)
        k=find(jobs(:,1)==f & jobs(:,2)==i); r=R(k([1 2 3 4]),:);
        done=all(r(1:3,3)==1) && all(r(1:3,1)<=10);
        J=inf; if done, J=mean(r(1:3,1)); end
        rows(end+1,:)={F(f).name,i,mat2str(F(f).cfg(i,:)),1000*J,r(4,2),r(4,3)==1,mean(r(1:3,2)),r(1,2),r(2,2),r(3,2),1000*r(1,1),1000*r(2,1),1000*r(3,1)}; %#ok<AGROW>
    end
end
T=cell2table(rows,'VariableNames',{'Family','Idx','Cfg','J_mm','DW7','S7Completed','DWflight','DW2','DW3','DW4','RMSE2_mm','RMSE3_mm','RMSE4_mm'});
writetable(T,'agent_grids.csv'); save('agent_grids.mat','T','F','P','jobs','R');
fprintf('GRIDS COMPLETE %s\n',char(datetime('now')));
end

function progress(n,N)
if mod(n,250)==0, fprintf('job %d / %d done %s\n',n,N,char(datetime('now'))); end
end
