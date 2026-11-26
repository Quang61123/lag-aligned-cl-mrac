function agent_r4_E4(stage)
%AGENT_R4_E4  E4: one-shot fresh Monte Carlo on draws not used for any selection.
%   build : E4_jobs.mat (100 draws x final profiles); draws generated with the distribution of
%           montecarlo_v2.m from RandStream('mt19937ar','Seed',9000); noise seeds 9001-9100
%           (9001-9050 S2+noise, 9051-9100 S4+noise); plant motor lag drawn, controllers nominal.
%   export: E4_raw.csv and E4_draws.csv (statistics in agent_r4_E4_stats.py)
g = load('gains.mat','P'); P = g.P; e = load('extended_controllers.mat','CC'); CC = e.CC;
s = load('guard_selected_controllers.mat','selected'); z = load('agent_grids.mat','F'); F = z.F;
by = @(n) CC(strcmp({CC.name}, n));
switch stage
case 'build'
    [names, Cs] = profiles(P, CC, s, F, by);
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
    jobs = struct('id',{},'tag',{},'P',{},'C',{},'S',{},'seed',{},'opt',{});
    for d = 1:numel(D), for c = 1:numel(Cs)
        Pn = P; Pn.tau_m = D(d).tm;
        jobs(end+1) = struct('id',0,'tag',sprintf('%s|%d|%d',names{c},D(d).b,D(d).seed),'P',Pn,'C',Cs{c},'S',D(d).S,'seed',D(d).seed,'opt',struct('saveWc',false)); %#ok<AGROW>
    end, end
    for k = 1:numel(jobs), jobs(k).id = k; end
    save('E4_jobs.mat','jobs','D','names'); fprintf('E4 jobs %d (%d profiles)\n', numel(jobs), numel(names)); disp(names');
    dr = table([D.seed]', [D.b]', [D.tm]', arrayfun(@(x) x.S.sc(1), D)', arrayfun(@(x) x.S.sc(2), D)', arrayfun(@(x) x.S.sc(11), D)', ...
        arrayfun(@(x) x.S.sc(6), D)', arrayfun(@(x) x.S.sc(7), D)', arrayfun(@(x) x.S.sc(12), D)', arrayfun(@(x) x.S.sc(9), D)', arrayfun(@(x) x.S.sc(10), D)', ...
        'VariableNames', {'seed','scenario','tau_m','mass','inertia','drag','dist_amp','fast_freq','phase','gust_t','gust_sign'});
    writetable(dr, 'E4_draws.csv');
case 'export'
    R = agent_r4_qcollect(fullfile(pwd,'E4_jobs.mat')); z = load('E4_jobs.mat','jobs'); tags = {z.jobs.tag}'; R.tag = tags(R.id);
    p = split(R.tag, '|'); R.Profile = p(:,1); R.Scenario = str2double(p(:,2)); R.Seed = str2double(p(:,3));
    R = sortrows(R, {'Scenario','Seed','Profile'}); writetable(R, 'E4_raw.csv'); fprintf('E4 rows %d\n', height(R));
end
end

function [names, Cs] = profiles(P, CC, s, F, by)
names = {'LQR','MRAC','NN-MRAC','CL-att G','CL-Inner G','CL-Both G'}; Cs = {CC(1), by('MRAC'), by('NN-MRAC'), s.selected(1), s.selected(3), s.selected(4)};
if isfile('E1g_guard.csv')
    Gt = readtable('E1g_guard.csv'); q = Gt(tf(Gt.GuardPass), :);
    if ~isempty(q)
        e = load('extended_controllers.mat','CC'); C = e.CC(strcmp({e.CC.name}, 'PRED-both'));
        C.kco = 0.25; C.kci = 0.25; C.lam = 2; C.lo = 0; C.go = max(q.gamma_o); C.gi = 10*C.go; C.motmod = 2; C.tau_lp = q.tau_ms(1)/1000; C.name = 'CL-LPF G';
        names{end+1} = 'CL-LPF G'; Cs{end+1} = C;
    end
end
Gs = readtable('E3_guard_candidates.csv');
for nm = {'GEO-DOB','INDI','INDI-RPM','L1'}
    q = Gs(strcmp(Gs.Family, nm{1}) & tf(Gs.GuardPass), :); if isempty(q), continue; end
    [~, j] = min(q.J_mm); fam = nm{1}; if strcmp(fam, 'INDI-RPM'), fam = 'INDI'; end
    f = find(strcmp({F.name}, fam)); C = agent_apply_cfg(F(f).C, F(f).kind, F(f).cfg(q.Idx(j),:)); C.name = [nm{1} ' G'];
    if strcmp(nm{1}, 'INDI-RPM'), C.indi_rpm = 1; end
    names{end+1} = [nm{1} ' G']; Cs{end+1} = C; %#ok<AGROW>
end
end

function b = tf(x)
if iscell(x), b = strcmpi(x, 'true') | strcmp(x, '1'); else, b = logical(x); end
end
