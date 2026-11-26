function create_simulink_model()
%CREATE_SIMULINK_MODEL  Builds control_system.slx programmatically.
%   The MATLAB Function blocks call exactly the same functions as the MATLAB
%   simulation (traj_ref, ctrl_step, plant_deriv, measure), so both
%   implementations share one algorithm. Workspace variables used by the
%   model (set by validate_simulink.m through Simulink.SimulationInput):
%     P, Cs (controller struct), trajid, sc (scenario vector), x0, xc0,
%     noise_ts (timeseries of the 12 sensor-noise channels), Tend
mdl = 'control_system';
if bdIsLoaded(mdl), close_system(mdl, 0); end
if exist([mdl '.slx'], 'file'), delete([mdl '.slx']); end
new_system(mdl); open_system(mdl);
set_param(mdl, 'Solver', 'ode4', 'FixedStep', 'P.dt', 'StopTime', 'Tend', ...
    'SaveOutput', 'off', 'SaveState', 'off', 'SignalLogging', 'on', ...
    'ReturnWorkspaceOutputs', 'on');

%% blocks ------------------------------------------------------------------
add_block('simulink/Sources/Clock', [mdl '/Clock'], 'Position', [30 40 60 70]);
add_block('simulink/Discrete/Zero-Order Hold', [mdl '/t_k'], 'SampleTime', 'P.dt', ...
    'Position', [100 40 140 70]);
mf(mdl, 'Reference', [190 30 330 80], ...
   sprintf(['function ref = fcn(t, trajid)\n' ...
    '[p, v, a, psi] = traj_ref(t, trajid);\nref = [p; v; a; psi];\n']), {'trajid'});
mf(mdl, 'Controller', [420 120 600 230], ...
   sprintf(['function [Wc, xc_next, aux] = fcn(xc, y, ref, P, Cs)\n' ...
    '[Wc, xc_next, aux] = ctrl_step(xc, y, ref, P, Cs);\n']), {'P','Cs'});
add_block('simulink/Discrete/Unit Delay', [mdl '/Controller state'], ...
    'InitialCondition', 'xc0', 'SampleTime', 'P.dt', 'Position', [450 270 500 310], ...
    'Orientation', 'left');
mf(mdl, 'Quadrotor dynamics', [700 120 860 200], ...
   sprintf(['function dx = fcn(x, Wc, t, P, sc)\n' ...
    'dx = plant_deriv(x, Wc, t, P, sc);\n']), {'P','sc'});
add_block('simulink/Continuous/Integrator', [mdl '/Integrator'], ...
    'InitialCondition', 'x0', 'Position', [910 140 950 180]);
add_block('simulink/Sources/From Workspace', [mdl '/Sensor noise'], ...
    'VariableName', 'noise_ts', 'SampleTime', 'P.dt', 'Interpolate', 'off', ...
    'OutputAfterFinalValue', 'Holding final value', 'Position', [700 330 790 360]);
add_block('simulink/Discrete/Zero-Order Hold', [mdl '/Sampler'], 'SampleTime', 'P.dt', ...
    'Position', [1000 140 1040 180]);
mf(mdl, 'Sensors', [880 320 1000 370], ...
   sprintf('function y = fcn(x, n)\ny = measure(x, n);\n'), {});
add_block('simulink/Sinks/To Workspace', [mdl '/log_x'], 'VariableName', 'sl_x', ...
    'SaveFormat', 'Array', 'SampleTime', 'P.dt', 'Position', [1100 60 1170 90]);
add_block('simulink/Sinks/To Workspace', [mdl '/log_Wc'], 'VariableName', 'sl_Wc', ...
    'SaveFormat', 'Array', 'SampleTime', 'P.dt', 'Position', [700 40 770 70]);
add_block('simulink/Sinks/To Workspace', [mdl '/log_aux'], 'VariableName', 'sl_aux', ...
    'SaveFormat', 'Array', 'SampleTime', 'P.dt', 'Position', [700 240 770 270]);
add_block('simulink/Sinks/To Workspace', [mdl '/log_ref'], 'VariableName', 'sl_ref', ...
    'SaveFormat', 'Array', 'SampleTime', 'P.dt', 'Position', [420 30 490 60]);
add_block('simulink/Signal Routing/Selector', [mdl '/Position'], 'InputPortWidth', '17', ...
    'Indices', '1:3', 'Position', [1100 120 1140 150]);
add_block('simulink/Sinks/Scope', [mdl '/Position scope'], 'Position', [1190 115 1220 155]);

%% wiring ------------------------------------------------------------------
L = @(a, b) add_line(mdl, a, b, 'autorouting', 'smart');
L('Clock/1', 't_k/1');
L('t_k/1', 'Reference/1');
L('Reference/1', 'Controller/3');
L('Reference/1', 'log_ref/1');
L('Controller state/1', 'Controller/1');
L('Controller/2', 'Controller state/1');
L('Controller/1', 'Quadrotor dynamics/2');
L('Controller/1', 'log_Wc/1');
L('Controller/3', 'log_aux/1');
L('t_k/1', 'Quadrotor dynamics/3');
L('Quadrotor dynamics/1', 'Integrator/1');
L('Integrator/1', 'Sampler/1');
L('Integrator/1', 'Quadrotor dynamics/1');
L('Sampler/1', 'Sensors/1');
L('Sensor noise/1', 'Sensors/2');
L('Sensors/1', 'Controller/2');
L('Sampler/1', 'log_x/1');
L('Integrator/1', 'Position/1');
L('Position/1', 'Position scope/1');
set_param(mdl, 'ZoomFactor', 'FitSystem');
save_system(mdl);
close_system(mdl);
fprintf('Created %s.slx\n', mdl);
end

function mf(mdl, name, pos, code, params)
% add a MATLAB Function block with the given code; mark listed inputs as
% (non-tunable) parameters taken from the workspace
blk = [mdl '/' name];
add_block('simulink/User-Defined Functions/MATLAB Function', blk, 'Position', pos);
rt = sfroot;
ch = rt.find('-isa', 'Stateflow.EMChart', 'Path', blk);
ch.Script = code;
for k = 1:numel(params)
    d = ch.find('-isa', 'Stateflow.Data', 'Name', params{k});
    d.Scope = 'Parameter'; d.Tunable = false;
end
end
