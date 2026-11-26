function agent_stage_eval()
%AGENT_STAGE_EVAL  Selected INDI and L1 (common rule, agent_select.m): S1-S10 (seed 1),
%   paired Monte Carlo on the archived 100 draw definitions of montecarlo_v2.mat
%   (50 S2+noise, 50 S4+noise; same draws/seeds as every other controller), and
%   fixed-budget S7 checks on noise seeds 3001-3100 (same seeds as the seed-1 pass
%   checks of the other profiles), with paired LQR runs.
diary('agent_stage_eval.log'); cl=onCleanup(@()diary('off'));
fprintf('EVAL START %s\n',char(datetime('now')));
z=load('agent_grids.mat','T','F','P'); T=z.T; F=z.F; P=z.P;
[Ci,ii]=agent_select(T,F,'INDI',P.budget); [Cl,il]=agent_select(T,F,'L1',P.budget);
e=load('extended_controllers.mat','CC'); Cq=e.CC(1);
Ci.l1_as=NaN; Ci.l1_wo=NaN; Ci.l1_wi=NaN; Ci.l1_scale=NaN; Cl.indi_po=NaN; Cl.indi_pi=NaN; Cl=orderfields(Cl,Ci);
sel=[Ci Cl]; info=[ii il]; disp(struct2table(info));
writetable(struct2table(info),'agent_selection.csv');
% ---- S1-S10
rows=cell(20,1);
parfor n=1:20
 k=mod(n-1,2)+1; s=floor((n-1)/2)+1; S=scenario_def(s); o=sim_run_comparison(P,sel(k),S,1); m=metrics(o,S);
 rows{n}=struct('Scenario',s,'Controller',sel(k).name,'RMSE5_mm',1000*m.RMSE5,'MAXE5_mm',1000*m.MAXE5,'DW',m.DW,'TV',m.TV,'WSAT',m.WSAT,'DHATP',m.DHATP,'Completed',o.completed,'AccuracyOK',o.completed&&m.RMSE5<=10);
end
B=struct2table(vertcat(rows{:})); writetable(B,'agent_benchmark.csv'); disp(B);
% ---- Monte Carlo
d=load('montecarlo_v2.mat','D'); D=d.D; nj=2*numel(D); rows=cell(nj,1);
parfor n=1:nj
 k=mod(n-1,2)+1; j=floor((n-1)/2)+1; dd=D(j); Pn=P; Pn.tau_m=dd.tm;
 o=sim_run(Pn,sel(k),dd.S,dd.seed); m=metrics(o,dd.S);
 rows{n}=struct('Draw',j,'Group',dd.b,'Controller',sel(k).name,'Seed',dd.seed,'RMSE5_mm',1000*m.RMSE5,'DW',m.DW,'TV',m.TV,'Completed',o.completed,'AccuracyOK',o.completed&&m.RMSE5<=10);
end
M=struct2table(vertcat(rows{:})); writetable(M,'agent_montecarlo.csv');
% ---- S7 multi-seed (3001-3100), paired with LQR
seeds=3001:3100; Cq.indi_po=NaN; Cq.indi_pi=NaN; Cq.l1_as=NaN; Cq.l1_wo=NaN; Cq.l1_wi=NaN; Cq.l1_scale=NaN;
for fn=setdiff(fieldnames(Ci)',fieldnames(Cq)'), Cq.(fn{1})=Ci.(fn{1}); end
Cq=orderfields(Cq,Ci); cs=[sel Cq]; nj=3*numel(seeds); rows=cell(nj,1); S7=scenario_def(7);
parfor n=1:nj
 k=mod(n-1,3)+1; j=floor((n-1)/3)+1; o=sim_run_comparison(P,cs(k),S7,seeds(j));
 rows{n}=struct('Seed',seeds(j),'Controller',cs(k).name,'DW7',o.dWrms,'Completed',o.completed);
end
V=struct2table(vertcat(rows{:})); writetable(V,'agent_s7_multiseed.csv');
L=V(strcmp(V.Controller,'LQR'),:); L=sortrows(L,'Seed'); out={};
for k=1:2
 q=sortrows(V(strcmp(V.Controller,sel(k).name),:),'Seed'); pass=q.Completed & q.DW7<=P.budget; [~,ci]=binofit(sum(pass),height(q));
 out(end+1,:)={sel(k).name,height(q),median(q.DW7),prctile(q.DW7,95),sum(pass),100*ci(1),100*ci(2),median(q.DW7./L.DW7),sum(q.DW7<=1.05*L.DW7)}; %#ok<AGROW>
end
Vs=cell2table(out,'VariableNames',{'Controller','N','MedianDW','P95DW','PassCount','PassCIlo_percent','PassCIhi_percent','MedianPairedLQRRatio','PairedLQRPass'});
writetable(Vs,'agent_s7_multiseed_summary.csv'); disp(Vs);
save('agent_eval.mat','sel','info','B','M','V','Vs');
fprintf('EVAL COMPLETE %s\n',char(datetime('now')));
end
