function mc_rows_export(matfile, outcsv)
%MC_ROWS_EXPORT  Long-format export of montecarlo_v2.mat used by agent_exports.py.
%   Writes one row per (draw, controller) with RMSE5 in mm, DW and completion flags.
o = load(matfile); n = 0; rows = cell(numel(o.D)*numel(o.names), 8);
for d = 1:numel(o.D)
    for c = 1:numel(o.names)
        n = n + 1; ok = double(~o.FL(d,c));
        rows(n,:) = {d, o.D(d).b, o.names{c}, o.D(d).seed, 1000*o.RM(d,c), o.DW(d,c), ok, ok};
    end
end
writetable(cell2table(rows, 'VariableNames', {'Draw','Group','Controller','Seed','RMSE5_mm','DW','Completed','AccuracyOK'}), outcsv);
end
