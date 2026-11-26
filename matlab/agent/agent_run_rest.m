function agent_run_rest()
%AGENT_RUN_REST  Stages after the grids: INDI/L1 evaluation, excitation, linear check.
agent_stage_eval(); agent_stage_excitation(); agent_stage_linear();
fprintf('REST COMPLETE %s\n',char(datetime('now')));
end
