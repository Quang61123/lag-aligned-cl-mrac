function S = scenario_def(id)
%SCENARIO_DEF  Simulation scenarios (identical for all controllers).
%   sc = [mass scale, inertia scale, cd rate, ca rate, disturbance on,
%         dist. amplitude scale, fast freq, slow freq, gust time, gust sign,
%         constant cd scale, fast phase]
%   DESIGN scenarios (used for tuning): S2, S3, S4.
%   Evaluation scenarios: S1, S5-S6 and S8-S10; S7 is a tuning constraint.
%   S3 reproduces the parametric test of the baseline (J = 2 J0,
%   cd = (1+0.1t) cd0, ca = (1+0.01t) ca0); S5 adds a 20 % mass increase.
%   S8-S10 use other trajectories, parameter values, disturbance amplitudes,
%   frequencies and gust times, all with sensor noise.
d0 = [1 3 0.03 10 1 1 0];                 % default sc(6:12)
switch id
    case 1,  S.name = 'S1 helix nominal';        S.traj = 1; S.T = 30; sc = [1 1 0 0 0];        S.noise = 0;
    case 2,  S.name = 'S2 photo path nominal';   S.traj = 2; S.T = 60; sc = [1 1 0 0 0];        S.noise = 0;
    case 3,  S.name = 'S3 helix parametric';     S.traj = 1; S.T = 30; sc = [1 2 0.1 0.01 0];   S.noise = 0;
    case 4,  S.name = 'S4 photo + disturbances'; S.traj = 2; S.T = 60; sc = [1 1 0 0 1];        S.noise = 0;
    case 5,  S.name = 'S5 photo + param + dist + noise'; S.traj = 2; S.T = 60; sc = [1.2 2 0.1 0.01 1]; S.noise = 1;
    case 6,  S.name = 'S6 set-point step';       S.traj = 3; S.T = 10; sc = [1 1 0 0 0];        S.noise = 0;
    case 7,  S.name = 'S7 hover noise only';     S.traj = 3; S.T = 20; sc = [1 1 0 0 0];        S.noise = 1;
    case 8,  S.name = 'S8 figure-eight (validation)'; S.traj = 4; S.T = 40;
             sc = [1.1 1.5 0 0 1]; d0 = [1.5 2 0.05 20 -1 1 0.7];      S.noise = 1;
    case 9,  S.name = 'S9 photo, other dist. (validation)'; S.traj = 2; S.T = 60;
             sc = [0.9 1.5 0 0 1]; d0 = [1.5 5 0.05 25 -1 2 0];        S.noise = 1;
    case 10, S.name = 'S10 fast helix, param. (validation)'; S.traj = 5; S.T = 30;
             sc = [1.15 2.5 0.05 0.01 1]; d0 = [0.8 4 0.1 15 1 1 1.2];  S.noise = 1;
end
S.sc = [sc d0];
S.id = id;
switch S.traj
    case 1, S.p0 = [0;0;0];
    case 2, S.p0 = [0;0;0];
    case 3, S.p0 = [1;1;2] - [1;1;1];
    case 4, S.p0 = [0;0;5];
    case 5, S.p0 = [2;0;0];
end
end
