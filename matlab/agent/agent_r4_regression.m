function agent_r4_regression()
%AGENT_R4_REGRESSION  agent_r4_sim == sim_run on this machine, and both against archived values.
s = load('guard_selected_controllers.mat'); e = load('extended_controllers.mat'); P = s.P;
G = readtable('guard_benchmark.csv'); D = readtable('extended_benchmark.csv'); A = readtable('agent_benchmark.csv');
F = load('agent_grids.mat','F'); F = F.F; Ci = F(strcmp({F.name},'INDI')).C; Ci.indi_po = 2; Ci.indi_pi = 0.5; Ci.tauf = 0.2;
cases = {s.selected(4),'GUARD-both',G; e.CC(strcmp({e.CC.name},'GEO-DOB')),'GEO-DOB',D; e.CC(1),'LQR',D; Ci,'INDI',A};
rows = {};
for k = 1:size(cases,1)
    for sc = [2 7]
        S = scenario_def(sc); o1 = sim_run_comparison(P, cases{k,1}, S, 1); o2 = agent_r4_sim(P, cases{k,1}, S, 1);
        m1 = metrics(o1, S); m2 = metrics(o2, S); T = cases{k,3}; q = T(strcmp(T.Controller, cases{k,2}) & T.Scenario == sc, :);
        rows(end+1,:) = {cases{k,2}, sc, 1000*m1.RMSE5, 1000*m2.RMSE5, q.RMSE5_mm(1), m1.DW, m2.DW, q.DW(1)}; %#ok<AGROW>
    end
end
X = cell2table(rows, 'VariableNames', {'Controller','Scenario','SimRun_mm','R4Sim_mm','Archived_mm','SimRun_DW','R4Sim_DW','Archived_DW'});
X.MaxAbsDiff = max(abs([X.SimRun_mm - X.R4Sim_mm, X.SimRun_mm - X.Archived_mm]), [], 2);
disp(X); writetable(X, 'r4_regression.csv');
end
