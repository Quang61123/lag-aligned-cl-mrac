function signature=validation_source_signature()
names={'ctrl_step.m','geo_dob_step.m','sim_run.m','plant_deriv.m','traj_ref.m', ...
 'quat2R.m','quatmul.m','R2quat.m','dist_fun.m','scenario_def.m', ...
 'design_specs.m','setup_params.m','ctrl_index.m','tune_grid.m','tune_eval.m', ...
 'phi_outer.m','phi_inner.m','measure.m','noise_seq.m','init_state.m','ctrl_init.m','metrics.m'};
here=fileparts(mfilename('fullpath'));signature=cell(numel(names),2);
for k=1:numel(names)
 signature(k,:)={names{k},sha256_file(fullfile(here,names{k}))};
end
end
