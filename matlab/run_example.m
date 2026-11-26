function out=run_example(profile)
% Eight-second S6 prefix using frozen gains; no tuning or training.
if nargin<1,profile='guard-both';end
here=fileparts(mfilename('fullpath'));old=pwd;cleanup=onCleanup(@()cd(old));cd(here);
switch lower(char(profile))
 case {'guard-both','guard-inner'}
  z=load(fullfile(here,'artifacts','guard_selected_controllers.mat'),'P','selected');
  k=4;if strcmpi(profile,'guard-inner'),k=3;end
  P=z.P;C=z.selected(k);
 case 'seed1-both'
  z=load(fullfile(here,'artifacts','gains.mat'),'P','C');P=z.P;C=z.C(7);
 otherwise,error('Use guard-both, guard-inner or seed1-both');
end
S=scenario_def(6);S.T=min(S.T,8);out=sim_run_comparison(P,C,S,1);m=metrics(out,S);
assert(out.completed,'Example did not complete');
folder=fullfile(here,'runs',['example_' char(datetime('now','Format','yyyyMMdd_HHmmss_SSS'))]);mkdir(folder);
T=table(string(profile),S.T,1000*m.RMSE5,m.DW,out.completed,'VariableNames',{'Profile','Duration_s','RMSE5_mm','DW','Completed'});
writetable(T,fullfile(folder,'summary.csv'));disp(T);fprintf('Example output: %s\n',folder);
end
