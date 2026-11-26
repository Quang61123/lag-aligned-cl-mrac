function audit_fresh_archive()
% Archive is read only for a discrepancy audit, never tuning or simulation inputs.
if ~isfile('../montecarlo_v2.mat'),return;end
a=load('montecarlo_v2.mat');b=load('../montecarlo_v2.mat');g=load('gains.mat','P','C');
assert(isequaln(a.D,b.D),'Archive draw definitions differ');
rows={};rep={};
for c=1:numel(a.names)
 changed=find(a.FL(:,c)~=b.FL(:,c));
 rows(end+1,:)={a.names{c},max(abs(a.RM(:,c)-b.RM(:,c))),numel(changed)};
 if strcmp(a.names{c},'MRAC')
  for k=changed'
   d=a.D(k);Pn=g.P;Pn.tau_m=d.tm;o=sim_run(Pn,g.C(c),d.S,d.seed);m=metrics(o,d.S);
   rep(end+1,:)={k,d.b,d.seed,a.FL(k,c),b.FL(k,c),o.failed,a.RM(k,c),b.RM(k,c),m.RMSE5};
  end
 end
end
T=cell2table(rows,'VariableNames',{'Controller','MaxAbsRMSEDiff_m','ChangedCompletionCount'});
writetable(T,'fresh_archive_mc_array_audit.csv');
if ~isempty(rep)
 Q=cell2table(rep,'VariableNames',{'Draw','Group','Seed','FreshFailed','ArchiveFailed','ReplayFailed','FreshRMSE_m','ArchiveRMSE_m','ReplayRMSE_m'});
 writetable(Q,'fresh_mrac_changed_draw_replay.csv');
end
fprintf('FRESH/ARCHIVE MC DRAW AUDIT COMPLETE\n');
end
