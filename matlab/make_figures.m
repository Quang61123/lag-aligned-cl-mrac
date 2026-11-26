%MAKE_FIGURES  Result figures (vector PDF) into the folder resolved by review_latex_dir().
clear; close all;
load('gains.mat', 'P', 'C'); load('results.mat', 'R', 'Mt', 'names');
% Display aliases only; archived controller IDs and numerical arrays are unchanged.
names_display=names;names_display(strcmp(names,'PROPOSED'))={'CL-Both'};
fd = fullfile(review_latex_dir(), 'figures'); if ~exist(fd, 'dir'), mkdir(fd); end
% fixed categorical colours (validated palette, slot order) + line styles
col = struct('PROPOSED',[42 120 214], 'B1',[235 104 52], 'MRAC',[27 175 122], ...
             'NN_MRAC',[237 161 0], 'CL_ucmd',[232 123 164], 'LQR',[0 131 0], 'CL_att',[74 58 167]);
sty = struct('PROPOSED','-', 'B1','--', 'MRAC','-.', 'NN_MRAC',':', 'CL_ucmd','--', 'LQR',':', 'CL_att','-.');
key = @(n) strrep(n, '-', '_');
cc  = @(n) col.(key(n))/255;
set(groot, 'defaultAxesFontSize', 8, 'defaultLineLineWidth', 1.0, ...
    'defaultAxesTickLabelInterpreter', 'latex', 'defaultTextInterpreter', 'latex', ...
    'defaultLegendInterpreter', 'latex');
ip = find(strcmp(names, 'PROPOSED'));
ord = [find(strcmp(names,'LQR')) find(strcmp(names,'B1')) find(strcmp(names,'MRAC')) ...
       find(strcmp(names,'NN-MRAC')) find(strcmp(names,'CL-ucmd')) find(strcmp(names,'CL-att')) ip];

%% Fig. 1 - S2 (nominal): 3-D reference and zoom of a U-turn --------------
f = figure('Units','centimeters','Position',[2 2 8.8 9]);
tl = tiledlayout(2,1,'TileSpacing','compact','Padding','compact');
nexttile; o = R{2,1}; plot3(o.pd(:,1), o.pd(:,2), o.pd(:,3), 'k-', 'LineWidth', 1.2); hold on;
o = R{2,ip}; plot3(o.p(:,1), o.p(:,2), o.p(:,3), '-', 'Color', cc('PROPOSED'));
grid on; xlabel('$x$ (m)'); ylabel('$y$ (m)'); zlabel('$z$ (m)'); view(-35, 30);
title('(a) reference and CL-Both', 'FontWeight', 'normal');
nexttile; o = R{2,1}; plot(o.pd(:,1), o.pd(:,2), 'k-', 'LineWidth', 1.6); hold on;
for c = ord
    o = R{2,c}; plot(o.p(:,1), o.p(:,2), sty.(key(names{c})), 'Color', cc(names{c}));
end
axis equal; xlim([8.6 11.9]); ylim([-0.6 3.6]); grid on;
xlabel('$x$ (m)'); ylabel('$y$ (m)'); title('(b) first U-turn (top view)', 'FontWeight', 'normal');
lg = legend(['Reference', names_display(ord)], 'NumColumns', 4, 'Box', 'off'); lg.Layout.Tile = 'south';
save_pdf(f, fullfile(fd, 'fig_traj3d.pdf'));

%% Fig. 2 - tracking-error norm: S3 (parametric) and S4 (disturbances) ----
f = figure('Units','centimeters','Position',[2 2 8.8 9]);
tl = tiledlayout(2,1,'TileSpacing','compact','Padding','compact');
for s = [3 4]
    nexttile; hold on;
    for c = ord
        o = R{s,c}; plot(o.t, vecnorm(o.p - o.pd, 2, 2), sty.(key(names{c})), 'Color', cc(names{c}));
    end
    grid on; ylabel('$\|p-p_d\|$ (m)'); set(gca, 'YScale', 'log'); ylim([1e-3 2]);
    title(sprintf('(%s) %s', char('a' + (s==4)), strrep(scenario_def(s).name, '+', '+')), 'FontWeight', 'normal');
end
xlabel(tl, 'time (s)', 'Interpreter', 'latex', 'FontSize', 8);
lg = legend(names_display(ord), 'NumColumns', 3, 'Box', 'off'); lg.Layout.Tile = 'south';
save_pdf(f, fullfile(fd, 'fig_errors.pdf'));

%% Fig. 3 - estimate of the translational uncertainty (S4, x-axis) ----------
% true d_o = dv/dt - u (contains the lag) and its physical part d_phys
f = figure('Units','centimeters','Position',[2 2 8.8 6]);
o = R{4,ip}; plot(o.t, o.dphys(:,1), 'k-', 'LineWidth', 1.4); hold on;
plot(o.t, o.dtrue(:,1), '-', 'Color', [0.6 0.6 0.6], 'LineWidth', 0.8);
dsel = [find(strcmp(names,'CL-ucmd')) find(strcmp(names,'CL-att')) ip];
for c = dsel
    o = R{4,c}; plot(o.t, -o.aux(:,4), sty.(key(names{c})), 'Color', cc(names{c}));
end
grid on; xlabel('time (s)'); ylabel('$d_x$, $\hat d_x$ (m/s$^2$)'); xlim([0 60]);
legend(['$d^{\rm phys}_x$ (CL-Both)', '$d_{o,x}$ (incl. lag)', names_display(dsel)], 'Location', 'northoutside', 'Box', 'off', 'NumColumns', 3);
save_pdf(f, fullfile(fd, 'fig_dhat.pdf'));

%% Fig. 4 - rotor-speed commands, S5 (noise), B1 vs PROPOSED --------------
f = figure('Units','centimeters','Position',[2 2 8.8 7]);
tl = tiledlayout(2,1,'TileSpacing','compact','Padding','compact');
csel = [find(strcmp(names,'B1')) ip];
for j = 1:2
    c = csel(j); nexttile; o = R{5,c}; h = plot(o.t, o.Wc, 'LineWidth', 0.5); grid on;
    ylabel('$\Omega_{c,i}$ (rad/s)'); ylim([0 1100]);
    title(sprintf('(%s) %s', char('a' + j - 1), names_display{c}), 'FontWeight', 'normal');
end
xlabel(tl, 'time (s)', 'Interpreter', 'latex', 'FontSize', 8);
lg = legend(h, {'$\Omega_1$','$\Omega_2$','$\Omega_3$','$\Omega_4$'}, 'NumColumns', 4, 'Box', 'off');
lg.Layout.Tile = 'south';
save_pdf(f, fullfile(fd, 'fig_control.pdf'));

%% Fig. 5 - equal-budget tuning: cost vs adaptation gain ------------------
f = figure('Units','centimeters','Position',[2 2 8.8 5.5]); hold on;
fn = {'MRAC','NN_MRAC','CL_ucmd','CL_att','PROPOSED'}; lab = {'MRAC','NN-MRAC','CL-ucmd','CL-att','CL-Both'};
for k = 1:numel(fn)
    tu = P.tune.(fn{k}); g = unique(tu.cfg(:,1)); Jg = nan(size(g));
    for i = 1:numel(g), Jg(i) = min(tu.J(tu.cfg(:,1) == g(i))); end
    Jg(~isfinite(Jg)) = NaN;
    plot(g, Jg, [sty.(fn{k}) 'o'], 'Color', col.(fn{k})/255, 'MarkerSize', 4, ...
        'MarkerFaceColor', col.(fn{k})/255);
end
set(gca, 'XScale', 'log'); grid on;
xlabel('adaptation gain $\gamma_o$ (with $\gamma_i = 10\,\gamma_o$)', 'Interpreter', 'latex');
ylabel('$J$ (m)', 'Interpreter', 'latex'); legend(lab, 'Box', 'off', 'Location', 'northoutside', 'NumColumns', 3);
save_pdf(f, fullfile(fd, 'fig_tuning.pdf'));

%% Fig. 6 - randomised Monte Carlo (S2 and S4 with noise) -------------------
if exist('montecarlo_v2.mat', 'file')
    MCv = load('montecarlo_v2.mat'); RMv = MCv.RM; FLv = MCv.FL; bidx = [MCv.D.b]';
    f = figure('Units','centimeters','Position',[2 2 8.8 8]);
    tl = tiledlayout(2,1,'TileSpacing','compact','Padding','compact');
    keep = find(~ismember(names, {'LQR','B1'}));
    for b = 1:2
        nexttile; hold on;
        for j = 1:numel(keep)
            c = keep(j); x = RMv(bidx == b, c); x = x(~FLv(bidx == b, c));
            boxchart(j*ones(numel(x),1), 1e3*x, 'BoxFaceColor', cc(names{c}), ...
                'MarkerColor', cc(names{c}), 'BoxWidth', 0.5);
        end
        grid on; xlim([0.4 numel(keep)+0.6]); ylabel('RMSE$_5$ (mm), log scale'); set(gca,'YScale','log');
        set(gca, 'XTick', 1:numel(keep), 'XTickLabel', names_display(keep));
        title(sprintf('(%s) S%d with noise, %d randomised runs', char('a'+b-1), MCv.base(b), MCv.NMC), 'FontWeight', 'normal');
    end
    save_pdf(f, fullfile(fd, 'fig_mc.pdf'));
end

%% Fig. 6b - motor-lag sensitivity -------------------------------------------
if exist('sweep_taum.mat', 'file')
    SW = load('sweep_taum.mat');
    f = figure('Units','centimeters','Position',[2 2 8.8 5.5]); hold on;
    for c = ord
        if any(strcmp(names{c}, {'LQR','B1'})), continue; end
        y = 1e3*SW.RT(:,c); y(SW.FT(:,c)) = NaN;
        plot(1e3*SW.tms, y, [sty.(key(names{c})) 'o'], 'Color', cc(names{c}), 'MarkerSize', 4, ...
            'MarkerFaceColor', cc(names{c}));
    end
    grid on; xlabel('plant motor time constant $\tau_m$ (ms), controllers assume 20 ms');
    ylabel('RMSE$_5$ in S4 (mm)');
    legend(names_display(ord(~ismember(names(ord), {'LQR','B1'}))), 'Box', 'off', 'Location', 'northoutside', 'NumColumns', 3);
    save_pdf(f, fullfile(fd, 'fig_taum.pdf'));
end

%% Fig. 7 - MATLAB vs Simulink ----------------------------------------------
if exist('simulink_validation.mat', 'file')
    load('simulink_validation.mat', 'V');
    v = V.S5_PROPOSED;
    f = figure('Units','centimeters','Position',[2 2 8.8 6.5]);
    tl = tiledlayout(2,1,'TileSpacing','compact','Padding','compact');
    nexttile; plot(v.t, v.p_matlab, '-', 'LineWidth', 1.4); hold on;
    set(gca, 'ColorOrderIndex', 1); plot(v.t, v.p_simulink, 'k--', 'LineWidth', 0.7);
    grid on; ylabel('$p$ (m)'); legend({'$x$','$y$','$z$','Simulink'}, 'Box','off', 'NumColumns', 4, 'Location','northoutside');
    nexttile; semilogy(v.t, max(vecnorm(v.p_matlab - v.p_simulink, 2, 2), 1e-16), 'k-');
    grid on; ylabel('$\|p_{\rm M} - p_{\rm S}\|$ (m)');
    xlabel(tl, 'time (s)', 'Interpreter', 'latex', 'FontSize', 8);
    save_pdf(f, fullfile(fd, 'fig_matlab_vs_simulink.pdf'));
end

%% Fig. 8 - linear prediction vs nonlinear simulation (step) ---------------
if exist('design_analysis.mat', 'file')
    load('design_analysis.mat', 'yl', 'yn', 'tl');
    f = figure('Units','centimeters','Position',[2 2 8.8 4.8]);
    plot(tl, yl, 'k-', 'LineWidth', 1.4); hold on; plot(tl, yn, '--', 'Color', col.PROPOSED/255);
    grid on; xlabel('time (s)'); ylabel('$x$ (m)');
    legend({'linearised cascade','nonlinear model (LQR)'}, 'Box','off', 'Location','southeast');
    save_pdf(f, fullfile(fd, 'fig_step_linear.pdf'));
end
fprintf('Figures written to %s\n', fd);
