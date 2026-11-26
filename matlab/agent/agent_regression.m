function agent_regression()
%AGENT_REGRESSION  Types 1-4 are unchanged by the INDI/L1 dispatch: re-run archived
%   profiles on S2/S4 and compare with guard_benchmark.csv / extended_benchmark.csv.
s=load('guard_selected_controllers.mat'); e=load('extended_controllers.mat'); P=s.P;
G=readtable('guard_benchmark.csv'); D=readtable('extended_benchmark.csv');
cases={s.selected(4),'GUARD-both',G; e.CC(strcmp({e.CC.name},'GEO-DOB')),'GEO-DOB',D; e.CC(1),'LQR',D; e.CC(strcmp({e.CC.name},'PRED-inner')),'PRED-inner',D};
rows={};
for k=1:size(cases,1)
 for sc=[2 4]
  o=sim_run_comparison(P,cases{k,1},scenario_def(sc),1); m=metrics(o,scenario_def(sc)); T=cases{k,3};
  q=T(strcmp(T.Controller,cases{k,2})&T.Scenario==sc,:); if ismember('Phase',T.Properties.VariableNames), q=q(strcmp(q.Phase,'retuned'),:); end
  rows(end+1,:)={cases{k,2},sc,1000*m.RMSE5,q.RMSE5_mm(1),abs(1000*m.RMSE5-q.RMSE5_mm(1))}; %#ok<AGROW>
 end
end
R=cell2table(rows,'VariableNames',{'Controller','Scenario','Now_mm','Archived_mm','AbsDiff_mm'}); disp(R); writetable(R,'agent_regression.csv');
end
