function agent_r4_E2(stage, nw)
%AGENT_R4_E2  E2 simulations: S7 (seed 1) of the main comparison profiles with full-rate
%   rotor commands, for command spectra and sampling-rate-independent activity metrics.
%   build : E2_jobs.mat;  export : E2_activity.csv and E2_Wc_<profile>.csv (1 kHz commands)
g = load('gains.mat','P'); P = g.P; e = load('extended_controllers.mat','CC'); CC = e.CC;
s = load('guard_selected_controllers.mat','selected'); z = load('agent_grids.mat','F'); F = z.F;
by = @(n) CC(strcmp({CC.name}, n));
names = {'LQR','MRAC','NN-MRAC','CL-att G','CL-Inner G','CL-Both G','GEO-DOB','INDI','L1'};
Cs = {CC(1), by('MRAC'), by('NN-MRAC'), s.selected(1), s.selected(3), s.selected(4), by('GEO-DOB'), ...
      agent_apply_cfg(F(strcmp({F.name},'INDI')).C, 'indi', [2 0.5 0.2]), agent_apply_cfg(F(strcmp({F.name},'L1')).C, 'l1', [10 5 10 1])};
switch stage
case 'build'
    jobs = struct('id',{},'tag',{},'P',{},'C',{},'S',{},'seed',{},'opt',{});
    for k = 1:numel(names)
        jobs(end+1) = struct('id',k,'tag',names{k},'P',P,'C',Cs{k},'S',scenario_def(7),'seed',1,'opt',struct('saveWc',true)); %#ok<AGROW>
    end
    save('E2_jobs.mat','jobs'); fprintf('E2 jobs %d\n', numel(jobs));
case 'export'
    [T, ~, res] = agent_r4_qcollect(fullfile(pwd,'E2_jobs.mat')); z = load('E2_jobs.mat'); T.Profile = {z.jobs(T.id).tag}';
    writetable(T, 'E2_activity.csv');
    for k = 1:numel(res)
        r = res{k}; nm = z.jobs(r.id).tag; writematrix(r.Wc_full, sprintf('E2_Wc_%s.csv', strrep(strrep(nm,' ','_'),'-','')));
    end
end
end
