function r2_build()
%R2_BUILD  Follow-up runs (motor constant, 40-seed guard, L1): writes R2_jobs.mat and R2_E4_draws.csv.
%   Run in an agent_r4_setup workspace that also holds E3_guard_candidates.csv.
g = load('gains.mat','P'); P = g.P; e = load('extended_controllers.mat','CC'); CC = e.CC;
s = load('guard_selected_controllers.mat','selected'); z = load('agent_grids.mat','F'); F = z.F;
by = @(n) CC(strcmp({CC.name}, n));
opt = struct('saveWc', false);
jobs = struct('id',{},'tag',{},'P',{},'C',{},'S',{},'seed',{},'opt',{});
add = @(tag,Pn,C,S,sd) struct('id',0,'tag',tag,'P',Pn,'C',C,'S',S,'seed',sd,'opt',opt);
gseeds = [4001 4002 4021:4040];

% ---- guard with 40 seeds -------------------------------------------------------
V = {by('PRED-none'), by('PRED-outer'), by('PRED-inner'), by('PRED-both')};
fam = {'CL-att','CL-Outer','CL-Inner','CL-Both'}; gam = {[40 80 160],[40 80 160],[160 320 640],[640 1280 2560]};
for k = 1:4, for gg = gam{k}
    C = V{k}; C.go = gg; C.gi = 10*gg;
    for sd = gseeds, jobs(end+1) = add(sprintf('G40|%s|%d|%d', fam{k}, gg, sd), P, C, scenario_def(7), sd); end %#ok<AGROW>
end, end
for gg = [640 1280 2560]
    C = lpf(by, gg);
    for sd = gseeds, jobs(end+1) = add(sprintf('G40|CL-LPF|%d|%d', gg, sd), P, C, scenario_def(7), sd); end %#ok<AGROW>
end
Gs = readtable('E3_guard_candidates.csv');
for r = 1:height(Gs)
    nm = Gs.Family{r}; C = cfgC(F, nm, Gs.Idx(r));
    for sd = gseeds, jobs(end+1) = add(sprintf('G40|%s|%d|%d', nm, Gs.Idx(r), sd), P, C, scenario_def(7), sd); end %#ok<AGROW>
end

% ---- item 6: L1 near the budget ----------------------------------------------------------
D = e4draws();
for idx = [35 36]
    C = cfgC(F, 'L1', idx);
    for sd = 5001:5100, jobs(end+1) = add(sprintf('L1v|%d|7|%d', idx, sd), P, C, scenario_def(7), sd); end %#ok<AGROW>
    for sc = 1:10, jobs(end+1) = add(sprintf('L1b|%d|%d|1', idx, sc), P, C, scenario_def(sc), 1); end %#ok<AGROW>
    for sc = [5 8 9 10], for sd = 6001:6010, jobs(end+1) = add(sprintf('L1e7|%d|%d|%d', idx, sc, sd), P, C, scenario_def(sc), sd); end, end %#ok<AGROW>
    for d = 1:numel(D)
        Pn = P; Pn.tau_m = D(d).tm;
        jobs(end+1) = add(sprintf('L1e4|%d|%d|%d', idx, D(d).b, D(d).seed), Pn, C, D(d).S, D(d).seed); %#ok<AGROW>
    end
end

% ---- item 3: CL-LPF with mis-specified motor constant ----------------------------------
both = s.selected(4); att = s.selected(1);
prof = {'CL-LPF', lpf(by,1280), 1280; 'CL-LPF', lpf(by,2560), 2560; ...
        'CL-Both', both, 1280; 'CL-Both', setg(both,2560), 2560; 'CL-att', att, att.go; 'LQR', CC(1), 0};
for tm = [0.01 0.02 0.04 0.06 0.08 0.10]
    Pn = P; Pn.tau_m = tm;
    for c = 1:size(prof,1), for sc = [2 3 4 7]
        jobs(end+1) = add(sprintf('TM|%s|%g|%d|%d', prof{c,1}, 1000*tm, prof{c,3}, sc), Pn, prof{c,2}, scenario_def(sc), 1); %#ok<AGROW>
    end, end
end

for k = 1:numel(jobs), jobs(k).id = k; end
save('R2_jobs.mat', 'jobs'); fprintf('R2 jobs %d\n', numel(jobs));
end

function C = setg(C, gg), C.go = gg; C.gi = 10*gg; end

function C = lpf(by, gg)
C = by('PRED-both'); C.kco = 0.25; C.kci = 0.25; C.lam = 2; C.lo = 0; C.go = gg; C.gi = 10*gg;
C.motmod = 2; C.tau_lp = 0.020; C.name = 'CL-LPF';
end

function D = e4draws()
% identical to agent_r4_E4 'build'
rs = RandStream('mt19937ar', 'Seed', 9000); base = [2 4]; D = struct([]);
for b = 1:2
    for n = 1:50
        S = scenario_def(base(b)); S.noise = 1;
        S.sc(1) = 0.9 + 0.3*rand(rs); S.sc(2) = 0.8 + 1.2*rand(rs);
        S.sc(11) = 0.7 + 0.8*rand(rs);
        S.sc(6) = 0.5 + rand(rs); S.sc(7) = 2 + 3*rand(rs);
        S.sc(12) = 2*pi*rand(rs); S.sc(9) = 5 + 35*rand(rs);
        S.sc(10) = sign(rand(rs) - 0.5);
        tm = 0.010 + 0.070*rand(rs);
        D(end+1).S = S; D(end).tm = tm; D(end).seed = 9000 + 50*(b-1) + n; D(end).b = base(b); %#ok<AGROW>
    end
end
dr = table([D.seed]', [D.b]', [D.tm]', arrayfun(@(x) x.S.sc(1), D)', arrayfun(@(x) x.S.sc(2), D)', arrayfun(@(x) x.S.sc(11), D)', ...
    arrayfun(@(x) x.S.sc(6), D)', arrayfun(@(x) x.S.sc(7), D)', arrayfun(@(x) x.S.sc(12), D)', arrayfun(@(x) x.S.sc(9), D)', arrayfun(@(x) x.S.sc(10), D)', ...
    'VariableNames', {'seed','scenario','tau_m','mass','inertia','drag','dist_amp','fast_freq','phase','gust_t','gust_sign'});
writetable(dr, 'R2_E4_draws.csv');
end

function C = harm(C)
f = {'indi_po','indi_pi','l1_as','l1_wo','l1_wi','l1_scale','indi_rpm','tau_lp'};
for k = 1:numel(f), if ~isfield(C, f{k}), C.(f{k}) = NaN; end, end
if isnan(C.indi_rpm), C.indi_rpm = 0; end
C = orderfields(C);
end

function C = cfgC(F, name, idx)
rpm = strcmp(name, 'INDI-RPM'); if rpm, name = 'INDI'; end
f = find(strcmp({F.name}, name)); C = agent_apply_cfg(F(f).C, F(f).kind, F(f).cfg(idx,:)); C.name = name;
if rpm, C.indi_rpm = 1; C.name = 'INDI-RPM'; end
C = harm(C);
end
