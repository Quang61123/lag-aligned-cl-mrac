%MONTECARLO_V2  Randomised Monte-Carlo study (identical draws for every controller).
%   Base scenarios: S2 (photography path) and S4 (photography path with
%   disturbances), both WITH sensor noise. Per run the following are drawn
%   uniformly: mass scale [0.9, 1.2], inertia scale [0.8, 2.0], drag scale
%   [0.7, 1.5], plant motor time constant [10, 80] ms (the controllers keep the
%   nominal 20 ms), disturbance amplitude scale [0.5, 1.5] (S4), fast
%   frequency [2, 5] rad/s, phase [0, 2 pi), gust time [5, 40] s, gust sign
%   +-1, and the noise seed. Paired comparisons: Wilcoxon signed-rank test and
%   the matched-pairs rank-biserial effect size r.
%   Saves montecarlo_v2.mat and metrics_MC_v2.csv.
clear; clc;
load('gains.mat', 'P', 'C');
NMC = 50; base = [2 4]; nC = numel(C);
rs = RandStream('mt19937ar', 'Seed', 2026);
D = struct([]);
for b = 1:numel(base)
    for n = 1:NMC
        S = scenario_def(base(b)); S.noise = 1;
        S.sc(1) = 0.9 + 0.3*rand(rs); S.sc(2) = 0.8 + 1.2*rand(rs);
        S.sc(11) = 0.7 + 0.8*rand(rs);
        S.sc(6) = 0.5 + rand(rs); S.sc(7) = 2 + 3*rand(rs);
        S.sc(12) = 2*pi*rand(rs); S.sc(9) = 5 + 35*rand(rs);
        S.sc(10) = sign(rand(rs) - 0.5);
        tm = 0.010 + 0.070*rand(rs);              % 10-80 ms
        D(end+1).S = S; D(end).tm = tm; D(end).seed = 1000*b + n; D(end).b = b; %#ok<SAGROW>
    end
end
if isempty(gcp('nocreate')), parpool('Processes'); end
jobs = cartesian_jobs(1:numel(D), 1:nC)'; nj = size(jobs,1);
rm = zeros(nj,1); mx = zeros(nj,1); dw = zeros(nj,1); fl = false(nj,1);
parfor n = 1:nj
    d = D(jobs(n,1)); Pn = P; Pn.tau_m = d.tm;     % plant motor lag only
    o = sim_run(Pn, C(jobs(n,2)), d.S, d.seed);
    M = metrics(o, d.S);
    rm(n) = M.RMSE5; mx(n) = M.MAXE5; dw(n) = M.DW; fl(n) = M.failed;
end
RM = reshape(rm, numel(D), nC); MX = reshape(mx, numel(D), nC);
DW = reshape(dw, numel(D), nC); FL = reshape(fl, numel(D), nC);
names = {C.name}'; ip = find(strcmp(names, 'PROPOSED'));
bidx = [D.b]';
rows = {};
for b = 1:numel(base)
    k = bidx == b;
    for c = 1:nC
        x = RM(k,c); okp = ~FL(k,c) & ~FL(k,ip);
        p = NaN; r = NaN; wins = NaN;
        if c ~= ip && sum(okp) > 5
            xp = RM(k,ip); dd = x(okp) - xp(okp);
            p = signrank(dd);
            dd = dd(dd ~= 0); rk = tiedrank(abs(dd)); r = (sum(rk(dd > 0)) - sum(rk(dd < 0)))/sum(rk);
            wins = sum(dd > 0);
        end
        rows(end+1,:) = {sprintf('S%d+noise', base(b)), names{c}, median(x(~FL(k,c))), ...
            mean(x(~FL(k,c))), std(x(~FL(k,c))), mean(MX(k & ~FL(:,c), c)), mean(DW(k,c)), ...
            sum(FL(k,c)), wins, p, r}; %#ok<SAGROW>
    end
end
T = cell2table(rows, 'VariableNames', {'Base','Controller','RMSE5_median','RMSE5_mean', ...
    'RMSE5_std','MAXE5_mean','DW_mean','failures','proposed_better','p_wilcoxon','effect_r'});
disp(T);
writetable(T, 'metrics_MC_v2.csv');
save('montecarlo_v2.mat', 'RM', 'MX', 'DW', 'FL', 'names', 'NMC', 'D', 'T', 'base');

% Additional experiments consume these freshly generated draws and gains.
fprintf('BASE MONTE CARLO SAVED; STARTING EXTENDED COMPARISON\n');
submission_experiments();
