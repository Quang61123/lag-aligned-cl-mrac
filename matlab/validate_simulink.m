%VALIDATE_SIMULINK  Runs control_system.slx with the same gains, noise and
%   scenarios as the MATLAB simulation and compares the results.
%   Saves simulink_validation.mat and metrics_matlab_vs_simulink.csv.
clear; clc;
load('gains.mat', 'P', 'C');
mdl = 'control_system';
if ~exist([mdl '.slx'], 'file'), create_simulink_model(); end
load_system(mdl);
val_sc = [2 5]; rows = {}; V = struct();
for s = val_sc
    S = scenario_def(s);
    N = round(S.T/P.dt);
    nz = noise_seq(P, S, 1, N + 1);
    ts = timeseries(nz', (0:N)'*P.dt);
    for c = 1:numel(C)
        om = sim_run(P, C(c), S, 1);                       % MATLAB reference
        in = Simulink.SimulationInput(mdl);
        in = in.setVariable('P', P);   in = in.setVariable('Cs', C(c));
        in = in.setVariable('trajid', S.traj); in = in.setVariable('sc', S.sc);
        in = in.setVariable('x0', init_state(P, S));
        in = in.setVariable('xc0', ctrl_init(P, C(c), S));
        in = in.setVariable('noise_ts', ts); in = in.setVariable('Tend', S.T - P.dt);
        tic; so = sim(in); tsl = toc;
        xs = squeeze(so.sl_x)'; Wcs = squeeze(so.sl_Wc)';   % (N x 17), (N x 4)
        k = 1:round(0.01/P.dt):N;                          % 100 Hz samples
        k = k(1:min(numel(k), size(om.p,1)));
        ps = xs(k, 1:3); pm = om.p(1:numel(k), :);
        pd = om.pd(1:numel(k), :);
        dmax = max(vecnorm(ps - pm, 2, 2));
        es = vecnorm(ps - pd, 2, 2); em = vecnorm(pm - pd, 2, 2); i5 = om.t(1:numel(k)) > 5;
        r_s = sqrt(mean(es(i5).^2)); r_m = sqrt(mean(em(i5).^2));
        Wcs = Wcs(1:min(size(Wcs,1), round(om.elapsed/P.dt)),:);
        dW = diff(Wcs); dw_s = sqrt(mean(dW(:).^2));
        rows(end+1,:) = {S.name, C(c).name, r_m, r_s, abs(r_s - r_m), dmax, om.dWrms, dw_s, tsl}; %#ok<SAGROW>
        fprintf('%-32s %-9s RMSE5 MATLAB %.5f  Simulink %.5f  max|dp| = %.2e m  (%.1f s)\n', ...
            S.name, C(c).name, r_m, r_s, dmax, tsl);
        V.(sprintf('S%d_%s', s, strrep(C(c).name, '-', '_'))) = struct('t', om.t(1:numel(k)), ...
            'p_matlab', pm, 'p_simulink', ps, 'pd', pd);
    end
end
T = cell2table(rows, 'VariableNames', {'Scenario','Controller','RMSE5_MATLAB','RMSE5_Simulink', ...
    'abs_diff','max_pos_diff','DW_MATLAB','DW_Simulink','sim_time_s'});
disp(T);
writetable(T, 'metrics_matlab_vs_simulink.csv');
save('simulink_validation.mat', 'V', 'T');
close_system(mdl, 0);
