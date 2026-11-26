function final_integrity_check()
% Required counts and cross-implementation checks from this run only.
here=fileparts(mfilename('fullpath'));cd(here);
a=load('montecarlo_v2.mat');assert(isequal(size(a.RM),[100 7]) && numel(a.D)==100);
ns=numel(a.D(1).S.sc);dr=zeros(100,6+ns);
for k=1:100
 q=a.D(k);dr(k,:)=[k,q.b,q.seed,a.base(q.b),q.tm,q.S.T,q.S.sc(:)'];
end
dn=[{'Draw','Group','Seed','BaseScenario','ActualMotorTau_s','Duration_s'},cellstr(compose('SC%02d',1:ns))];
writetable(array2table(dr,'VariableNames',dn),'mc_draw_definitions.csv');
b=load('sweep_ts.mat');assert(isequal(size(b.RMC),[50 2 5]));
c=load('extended_montecarlo.mat');assert(height(c.Tm)==600 && numel(c.D)==100);
d=load('extended_benchmark.mat');assert(height(d.Te)==120);
e=load('same_gain_checkpoint.mat');assert(height(e.T)==40);
gg=load('geometric_dob_design.mat');assert(size(gg.gcfg,1)==966 && numel(gg.jg)==966);
geoRows=d.Te(strcmp(d.Te.Controller,'GEO-DOB') & ismember(d.Te.Scenario,[2 3 4]),:);
assert(abs(mean(geoRows.RMSE5_mm)-1000*min(gg.jg))<1e-7,'Geometric evaluation disagrees with tuning');
pg=load('predictor_grid.mat');assert(isequal(size(pg.J),[4 132]));
rows=[];labels=cell(528,1);at=0;
for k=1:4
 for n=1:132
  at=at+1;rows(at,:)=[pg.cfg(n,:),1000*pg.J(k,n),pg.A(k,n)];labels{at}=pg.selected(k).name;
 end
end
GT=[table(labels,'VariableNames',{'Controller'}),array2table(rows,'VariableNames',{'go','lo','kc','lambda','J_mm','DW7'})];
writetable(GT,'predictor_full_grid.csv');
w=load('worker_endpoint_checks.mat');assert(all(w.errs==0));
f=load('full_endpoint_checks.mat');assert(all(f.endpoint_full(:)<1e-8));
v=readtable('metrics_matlab_vs_simulink.csv');assert(height(v)==14);
assert(all(v.max_pos_diff<1e-6) && all(v.abs_diff<1e-6),'Simulink discrepancy');
audit_fresh_archive();
files=dir(fullfile(here,'*.m'));hh=cell(numel(files),2);
for k=1:numel(files),hh(k,:)={files(k).name,sha256_file(fullfile(here,files(k).name))};end
writetable(cell2table(hh,'VariableNames',{'File','SHA256'}),'final_source_hashes.csv');
counts=table(70,700,500,40,120,600,height(v),max(v.max_pos_diff), ...
'VariableNames',{'OriginalBenchmark','OriginalMC','SamplingMC','SameGain','ExtendedBenchmark','ExtendedMC','SimulinkPairs','MaxPositionDiff_m'});
writetable(counts,'final_integrity_counts.csv');save('final_integrity.mat','counts');
fid=fopen('stage_status.tsv','a');fprintf(fid,'final_integrity_check\tPASS\t%s\n',char(datetime('now')));fclose(fid);
fprintf('FINAL INTEGRITY PASS\n');
end
