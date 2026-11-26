function agent_r4_R6_factorial(R)
%AGENT_R4_R6_FACTORIAL  Re-export figures/unified_factorial.pdf with the
%   LaTeX interpreter and 8 pt axes of make_figures.m (data and content unchanged).
A = fullfile(R, 'matlab', 'artifacts'); if ~isfolder(A), A = fullfile(R, 'Code', 'artifacts'); end; out = fullfile(R, 'figures', 'unified_factorial.pdf'); if ~isfolder(fileparts(out)), mkdir(fileparts(out)); end
q = readtable(fullfile(A, 'predictor_same_gain.csv')); q = q(q.Scenario == 7, :); v = q.DW;
c = load(fullfile(A, 'gains.mat'), 'P');
f = figure('Visible', 'off', 'Units', 'centimeters', 'Position', [2 2 8.8 6.2]);
set(f, 'defaultAxesFontSize', 8, 'defaultAxesTickLabelInterpreter', 'latex', 'defaultTextInterpreter', 'latex', 'defaultLegendInterpreter', 'latex');
b = bar(v, 0.6); b.FaceColor = [0.12 0.47 0.71]; hold on
yline(c.P.budget, '--r', 'S7 budget', 'Interpreter', 'latex', 'FontSize', 8, 'LabelHorizontalAlignment', 'left');
set(gca, 'XTickLabel', {'CL-att', 'CL-Outer', 'CL-Inner', 'CL-Both'}, 'FontSize', 8, 'TickLabelInterpreter', 'latex');
ylabel('S7 activity $\Delta\Omega$ (rad/s)', 'Interpreter', 'latex'); title('Same gain: $\gamma_o = 2560$', 'Interpreter', 'latex', 'FontSize', 8); grid on
ylim([0 1.15*max(v)]);
exportgraphics(f, out, 'ContentType', 'vector'); close(f);
fprintf('wrote %s\n', out);
end
