function agent_redraw_figs(A0, OUT)
% Redraw three result figures from archived CSVs (no simulation is rerun, no CSV is written).
%   r4_main_results.pdf : panel titles without internal labels; INDI-2nd G added
%   r4_E1_mechanism.pdf : panel titles without internal labels
%   r4_indi_tuning.pdf  : readable log ticks, staggered S7 labels
% Usage: agent_redraw_figs(<results dir>, <out dir>)
if ~exist(OUT, 'dir'), mkdir(OUT); end
FN = 'Times New Roman';
rd = @(f) readtable(f, 'TextType', 'string', 'VariableNamingRule', 'preserve');

%% ---------------------------------------------------------------- main results
D = rd(fullfile(A0, 'r4tab', 'r4_det_main_check.csv'));
R = rd(fullfile(A0, 'studies', 'E4', 'E4_raw.csv'));
E = rd(fullfile(A0, 'followup_b', 'r5_eval.csv'));
e = E(E.fam == "INDI-2nd", :); e = e(1, :);
mc = [];
for f = ["R5_stage3.csv", "R5_stage2.csv", "R5_stage1.csv"]
    S = rd(fullfile(A0, 'followup_b', f));
    q = S(S.fam == "INDI-2nd" & S.seed >= 9001 & S.seed <= 9100 & ismember(S.sc, [2 4]), :);
    if ~isempty(q), mc = q; fprintf('INDI-2nd fresh MC rows from %s: %d\n', f, height(q)); break; end
end
assert(~isempty(mc) && height(mc) == 100, 'INDI-2nd fresh MC rows not found (expected 100)');
ORDER = ["LQR", "MRAC", "NN-MRAC", "CL-att G", "CL-Inner G", "CL-Both G", "CL-LPF G", "GEO-DOB G", "INDI G", "INDI-RPM G", "INDI-2nd G"];
COL = ["#7f7f7f", "#bcbd22", "#8c564b", "#1f77b4", "#2ca02c", "#d62728", "#ff9896", "#9467bd", "#ff7f0e", "#ffbb78", "#e377c2"];
n = numel(ORDER); des = nan(1, n); ev = nan(1, n);
for i = 1:n-1
    r = D(D.Profile == ORDER(i), :); assert(height(r) == 1, 'profile %s missing', ORDER(i)); des(i) = r.design; ev(i) = r.eval6;
end
des(n) = e.J; ev(n) = e.eval6;
fig = figure('Visible', 'off', 'Units', 'inches', 'Position', [1 1 7.16 6.4], 'Color', 'w');
tl = tiledlayout(fig, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
vals = {des, ev}; tt = {'(a) design cost, S2-S4', '(b) Eval6, S1, S5, S6, S8-S10'};
for k = 1:2
    ax = nexttile(tl); hold(ax, 'on'); v = vals{k};
    for i = 1:n
        bar(ax, i, v(i), 0.8, 'FaceColor', COL(i), 'EdgeColor', 'none');
        text(ax, i, v(i) * 1.08, sprintf('%.0f', v(i)), 'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom', 'FontSize', 7.5, 'FontName', FN);
    end
    set(ax, 'YScale', 'log', 'XTick', 1:n, 'XTickLabel', ORDER, 'XTickLabelRotation', 45, 'FontName', FN, 'FontSize', 8.5, 'Box', 'on', 'TickLabelInterpreter', 'none');
    ylim(ax, [min(v) / 1.6, max(v) * 2.2]); xlim(ax, [0.3 n + 0.7]); ylabel(ax, 'mean RMSE_5 (mm)'); title(ax, tt{k}, 'FontWeight', 'normal', 'FontSize', 9.5);
end
sc = [2 4]; tt = {'(c) Monte Carlo, S2 + noise', '(d) Monte Carlo, S4 + noise'};
for k = 1:2
    ax = nexttile(tl); hold(ax, 'on');
    for i = 1:n
        if i < n
            x = R.RMSE5_mm(R.Scenario == sc(k) & R.Profile == ORDER(i) & R.Completed == 1);
        else
            x = mc.RMSE5_mm(mc.sc == sc(k) & mc.Completed == 1);
            fprintf('INDI-2nd S%d: n=%d median=%.1f\n', sc(k), numel(x), median(x));
        end
        boxchart(ax, i * ones(numel(x), 1), x, 'BoxFaceColor', COL(i), 'BoxFaceAlpha', 0.8, 'BoxWidth', 0.6, 'MarkerStyle', '.', 'MarkerColor', 'k', 'MarkerSize', 5, 'WhiskerLineColor', 'k', 'BoxEdgeColor', 'k');
    end
    set(ax, 'YScale', 'log', 'XTick', 1:n, 'XTickLabel', ORDER, 'XTickLabelRotation', 45, 'FontName', FN, 'FontSize', 8.5, 'Box', 'on', 'TickLabelInterpreter', 'none');
    xlim(ax, [0.3 n + 0.7]); ylabel(ax, 'RMSE_5 (mm)'); title(ax, tt{k}, 'FontWeight', 'normal', 'FontSize', 9.5);
end
save2(fig, OUT, 'r4_main_results');

%% ---------------------------------------------------------------- E1 mechanism
CUR = sortrows(rd(fullfile(A0, 'studies', 'E1', 'E1c_curve.csv')), 'tau_m0_ms'); A = rd(fullfile(A0, 'studies', 'E1', 'E1a.csv'));
fig = figure('Visible', 'off', 'Units', 'inches', 'Position', [1 1 7.0 2.8], 'Color', 'w');
tl = tiledlayout(fig, 1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
ax = nexttile(tl); hold(ax, 'on'); ok = isfinite(CUR.J105_mm);
plot(ax, CUR.ratio(ok), CUR.J105_mm(ok), 'o-', 'Color', '#d62728', 'MarkerFaceColor', '#d62728', 'MarkerSize', 5, 'LineWidth', 1.1);
ok = isfinite(CUR.J125_mm);
plot(ax, CUR.ratio(ok), CUR.J125_mm(ok), 's--', 'Color', '#1f77b4', 'MarkerFaceColor', '#1f77b4', 'MarkerSize', 5, 'LineWidth', 1.1);
xline(ax, 1, 'k:', 'LineWidth', 0.8);
xlabel(ax, '\tau_{m0}/\tau_m (plant \tau_m = 60 ms)'); ylabel(ax, 'best admissible J (mm)');
legend(ax, {'1.05\timesLQR', '1.25\timesLQR'}, 'Box', 'off', 'Location', 'northwest', 'FontSize', 8);
title(ax, '(a) motor-model constant', 'FontWeight', 'normal', 'FontSize', 9); set(ax, 'FontName', FN, 'FontSize', 8.5, 'Box', 'on');
ax = nexttile(tl); hold(ax, 'on'); nm = ["CL-att", "CL-Both", "CL-Both-matched", "CL-Inner"]; cc = ["#1f77b4", "#d62728", "#ff9896", "#2ca02c"];
for i = 1:4
    q = sortrows(A(A.Config == nm(i) & A.gamma_o == 2560, :), 'tau_m_ms'); ok = isfinite(q.J_mm);
    plot(ax, q.tau_m_ms(ok), q.J_mm(ok), 'o-', 'Color', cc(i), 'MarkerFaceColor', cc(i), 'MarkerSize', 5, 'LineWidth', 1.1);
end
xlabel(ax, 'plant \tau_m (ms), no sensor noise'); ylabel(ax, 'J (mm), \gamma_o = 2560');
legend(ax, cellstr(nm), 'Box', 'off', 'Location', 'northwest', 'FontSize', 8);
title(ax, '(b) same gain, no noise', 'FontWeight', 'normal', 'FontSize', 9); set(ax, 'FontName', FN, 'FontSize', 8.5, 'Box', 'on');
save2(fig, OUT, 'r4_E1_mechanism');

%% ---------------------------------------------------------------- INDI tuning slices
q = rd(fullfile(A0, 'studies', 'E3', 'E3_indi_grid.csv')); adm = strcmpi(string(q.adm), "true");
sel = struct('kp', 2.0, 'ka', 0.5, 'tau', 0.2); dims = ["kp", "ka", "tau"]; labs = {'\kappa_p', '\kappa_a', '\tau (s)'};
fig = figure('Visible', 'off', 'Units', 'inches', 'Position', [1 1 7.16 2.7], 'Color', 'w');
tl = tiledlayout(fig, 1, 3, 'TileSpacing', 'compact', 'Padding', 'compact'); axs = gobjects(1, 3); yl = [inf -inf];
for k = 1:3
    oth = setdiff(dims, dims(k), 'stable');
    m = abs(q.(oth(1)) - sel.(oth(1))) < 1e-9 & abs(q.(oth(2)) - sel.(oth(2))) < 1e-9 & isfinite(q.J_mm);
    x = q.(dims(k))(m); y = q.J_mm(m); a = adm(m); dw = q.DW7(m); [x, o] = sort(x); y = y(o); a = a(o); dw = dw(o);
    ax = nexttile(tl); axs(k) = ax; hold(ax, 'on');
    h1 = plot(ax, x, y, 'o-', 'Color', '#ff7f0e', 'MarkerFaceColor', '#ff7f0e', 'MarkerSize', 4, 'LineWidth', 1.1);
    h2 = plot(ax, x(~a), y(~a), 'kx', 'MarkerSize', 8, 'LineWidth', 1.1);
    xline(ax, sel.(dims(k)), ':', 'Color', '#d62728', 'LineWidth', 0.8);
    tk = unique(x)'; if numel(tk) > 5, tk = tk(ismember(round(tk, 6), [0.01 0.02 0.05 0.1 0.2 0.5])); end
    set(ax, 'XScale', 'log', 'YScale', 'log', 'XTick', tk, 'XTickLabel', compose('%g', tk), 'XMinorTick', 'off', 'FontName', FN, 'FontSize', 8.5, 'Box', 'on', 'XGrid', 'on', 'YGrid', 'on', 'XMinorGrid', 'off', 'YMinorGrid', 'off', 'GridAlpha', 0.2);
    setappdata(ax, 'lab', [x(:), y(:), dw(:)]);
    xlim(ax, [min(x) / 1.4, max(x) * 1.4]); xlabel(ax, labs{k}); yl = [min(yl(1), min(y)), max(yl(2), max(y))];
    if k == 1, ylabel(ax, 'design cost J (mm)'); legend(ax, [h1 h2], {'J', 'S7 budget violated'}, 'Box', 'off', 'Location', 'northwest', 'FontSize', 7.5); end
end
for k = 1:3, ylim(axs(k), [yl(1) / 1.35, yl(2) * 1.8]); end
% S7-activity labels: greedy placement, first candidate position that does not overlap an earlier label
cand = {1.10, 'center', 'bottom'; 1/1.10, 'center', 'top'; 1.32, 'center', 'bottom'; 1/1.32, 'center', 'top'; 1.60, 'center', 'bottom'; 1/1.60, 'center', 'top'};
for k = 1:3
    ax = axs(k); L = getappdata(ax, 'lab'); P = zeros(0, 4);
    for i = 1:size(L, 1)
        for c = 1:size(cand, 1)
            h = text(ax, L(i, 1), L(i, 2) * cand{c, 1}, sprintf('%.1f', L(i, 3)), 'HorizontalAlignment', cand{c, 2}, 'VerticalAlignment', cand{c, 3}, 'FontSize', 7, 'FontName', FN);
            drawnow; h.Units = 'pixels'; e = h.Extent; h.Units = 'data';
            hit = any(e(1) < P(:,1)+P(:,3)+1 & P(:,1) < e(1)+e(3)+1 & e(2) < P(:,2)+P(:,4)+1 & P(:,2) < e(2)+e(4)+1);
            if ~hit || c == size(cand, 1), P(end+1, :) = e; break; else, delete(h); end %#ok<AGROW>
        end
    end
end
save2(fig, OUT, 'r4_indi_tuning');
fprintf('saved to %s\n', OUT);
end

function save2(fig, OUT, name)
drawnow; ax = findall(fig, 'Type', 'axes'); nov = 0; nt = 0;   % report overlapping in-axes text labels
for a = ax'
    t = findall(a, 'Type', 'text', '-and', 'Parent', a); t = t(arrayfun(@(h) ~isempty(h.String), t)); E = zeros(numel(t), 4);
    for i = 1:numel(t)
        t(i).Units = 'pixels'; E(i, :) = t(i).Extent;
    end
    nt = nt + numel(t);
    for i = 1:numel(t), for j = i+1:numel(t)
        if E(i,1) < E(j,1)+E(j,3) && E(j,1) < E(i,1)+E(i,3) && E(i,2) < E(j,2)+E(j,4) && E(j,2) < E(i,2)+E(i,4), nov = nov + 1; fprintf('  overlap in %s: "%s" / "%s"\n', name, string(t(i).String), string(t(j).String)); end
    end, end
end
fprintf('%s: %d text labels, %d overlapping pairs\n', name, nt, nov);
exportgraphics(fig, fullfile(OUT, [name '.pdf']), 'ContentType', 'vector');
exportgraphics(fig, fullfile(OUT, [name '.png']), 'Resolution', 110);
close(fig);
end
