function W = agent_r4_setup(R)
%AGENT_R4_SETUP  Working folder for the E1-E4 studies (local temp): matlab/*.m, matlab/agent/*.m,
%   matlab/agent/overrides_studies/*.m (later files override earlier ones), archived inputs. R is the repository root.
%   Writes source_sha256.csv and input_sha256.csv.
code = fullfile(R, 'matlab'); if ~isfolder(code), code = fullfile(R, 'Code'); end   % repository or archive layout
W = fullfile(tempdir, ['clmrac_studies_' char(datetime('now','Format','yyyyMMdd_HHmmss'))]); mkdir(W);
src = {code, fullfile(code,'agent'), fullfile(code,'agent','overrides_studies')}; h = cell(0,3);
for s = 1:numel(src)
    ff = dir(fullfile(src{s}, '*.m'));
    for k = 1:numel(ff), copyfile(fullfile(src{s}, ff(k).name), W); h(end+1,:) = {src{s}, ff(k).name, ''}; end %#ok<AGROW>
end
ff = dir(fullfile(W, '*.m')); hs = cell(numel(ff), 2);
for k = 1:numel(ff), hs(k,:) = {ff(k).name, sha256_file(fullfile(W, ff(k).name))}; end
writetable(cell2table(hs, 'VariableNames', {'File','SHA256'}), fullfile(W, 'source_sha256.csv'));
in = {fullfile(code,'artifacts','gains.mat'), fullfile(code,'artifacts','extended_controllers.mat'), ...
      fullfile(code,'artifacts','guard_selected_controllers.mat'), fullfile(code,'artifacts','montecarlo_v2.mat'), ...
      fullfile(code,'artifacts','guard_benchmark.csv'), fullfile(code,'artifacts','extended_benchmark.csv'), ...
      fullfile(code,'artifacts','agent','agent_grids.csv'), fullfile(code,'artifacts','agent','agent_grids.mat'), ...
      fullfile(code,'artifacts','agent','agent_benchmark.csv'), fullfile(code,'artifacts','agent','agent_selection.csv')};
hi = cell(numel(in), 2);
for k = 1:numel(in), copyfile(in{k}, W); [~,b,e] = fileparts(in{k}); hi(k,:) = {[b e], sha256_file(in{k})}; end
writetable(cell2table(hi, 'VariableNames', {'Input','SHA256'}), fullfile(W, 'input_sha256.csv'));
end
