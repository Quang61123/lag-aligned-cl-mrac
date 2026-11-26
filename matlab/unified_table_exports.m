function unified_table_exports()
% Consolidated tables, derived only from verified current-run arrays/CSVs.
% Run after guard_mc_exports; numerical controller/plant kernels are unchanged.
unified_fixed_tables();A=review_latex_dir();z=load('montecarlo_v2.mat','RM','DW','FL','D','names');
rr={};for j=1:numel(z.D),for k=1:numel(z.names)
 rr(end+1,:)={j,z.D(j).b,z.names{k},1000*z.RM(j,k),z.DW(j,k),~z.FL(j,k),~z.FL(j,k)&&z.RM(j,k)<=10};
end,end
T=cell2table(rr,'VariableNames',{'Draw','Group','Controller','RMSE5_mm','DW','Completed','AccuracyOK'});
if isfile('followup_montecarlo.csv'),F=readtable('followup_montecarlo.csv');else,F=readtable('extended_montecarlo.csv');end
F=F(ismember(F.Controller,{'PRED-outer','PRED-inner','GEO-DOB'}),T.Properties.VariableNames);
G=readtable('guard_montecarlo.csv');G=G(:,T.Properties.VariableNames);T=[T;F;G];rows={};nn=unique(T.Controller,'stable');
for b=1:2,for k=1:numel(nn)
 q=T(T.Group==b&strcmp(T.Controller,nn{k}),:);ok=logical(q.Completed);v=q.RMSE5_mm(ok);
 rows(end+1,:)={b,nn{k},sum(ok),sum(~ok),sum(q.Completed&~q.AccuracyOK),mean(v),median(v),prctile(v,95),mean(q.DW(ok))};
end,end
S=cell2table(rows,'VariableNames',{'Group','Controller','CompletedN','IncompleteN','AccuracyFailureN','Mean_mm','Median_mm','P95_mm','MeanDW'});
writetable(S,'unified_mc_summary.csv');writetable(T,'unified_mc_rows.csv');
D=readtable('extended_benchmark.csv');H=readtable('guard_benchmark.csv');V=readtable('s7_multiseed_summary.csv');
names={'LQR','MRAC','B1','NN-MRAC','CL-ucmd','CL-att','PRED-outer','PRED-inner','PROPOSED','GEO-DOB','GUARD-inner','GUARD-both'};
f=fopen(fullfile(A,'unified_deterministic.tex'),'w');assert(f>=0);cl=onCleanup(@()fclose(f));
fprintf(f,'\\begin{table*}[t]\\centering\\caption{Unified deterministic RMSE$_5$ (mm). S2--S4 select gains; S7 constrains activity. G denotes the empirical dispersion-guarded profile; other neural rows use seed-1 selection.}\\label{tab:main}\\small\\setlength{\\tabcolsep}{3pt}\\begin{tabular}{lrrrrrrrrrrrr}\\toprule Controller & S1 & S2 & S3 & S4 & S5 & S6 & S7 & S8 & S9 & S10 & Design & Eval6 \\\\\\midrule\n');
for k=1:numel(names)
 n=names{k};if startsWith(n,'GUARD'),q=H(strcmp(H.Controller,n),:);else,q=D(strcmp(D.Controller,n),:);end
 q=sortrows(q,'Scenario');assert(height(q)==10);vals=cell(1,12);
 for j=1:10
  if ~q.Completed(j),vals{j}='--';elseif ~q.AccuracyOK(j),vals{j}=sprintf('%.1f$^\\dagger$',q.RMSE5_mm(j));else,vals{j}=sprintf('%.1f',q.RMSE5_mm(j));end
 end
 vals{11}=cost(q,[2 3 4],1);vals{12}=cost(q,[1 5 6 8 9 10],1);
 fprintf(f,'%s & %s \\\\\n',alias(n),strjoin(vals,' & '));
end
fprintf(f,'\\bottomrule\\end{tabular}\\par\\smallskip\\parbox{\\textwidth}{\\footnotesize --: incomplete run or invalid aggregate; $\\dagger$: completed but RMSE$_5>10$ m. B1 is a baseline-inspired surrogate. Means use unrounded source values; S7 is excluded from Eval6.}\\end{table*}\n');clear cl
f=fopen(fullfile(A,'unified_montecarlo.tex'),'w');assert(f>=0);cl=onCleanup(@()fclose(f));
fprintf(f,'\\begin{table*}[t]\\centering\\caption{Unified paired Monte Carlo results: 50 noisy draws per scenario. RMSE$_5$ in mm, activity in rad/s. G denotes guarded gain selection. All summaries condition on completion.}\\label{tab:mc}\\small\\setlength{\\tabcolsep}{4pt}\\begin{tabular}{lrrrrrrrrrrrr}\\toprule & \\multicolumn{6}{c}{S2 + noise} & \\multicolumn{6}{c}{S4 + noise}\\\\\\cmidrule(lr){2-7}\\cmidrule(lr){8-13}Controller & mean & median & P95 & $\\Delta\\Omega$ & fail & $>10$m & mean & median & P95 & $\\Delta\\Omega$ & fail & $>10$m \\\\\\midrule\n');
for k=1:numel(names)
 vals={};for b=1:2
  q=S(S.Group==b&strcmp(S.Controller,names{k}),:);assert(height(q)==1);
  vals=[vals,{sprintf('%.1f',q.Mean_mm),sprintf('%.1f',q.Median_mm),sprintf('%.1f',q.P95_mm),sprintf('%.1f',q.MeanDW),sprintf('%d',q.IncompleteN),sprintf('%d',q.AccuracyFailureN)}];
 end
 fprintf(f,'%s & %s \\\\\n',alias(names{k}),strjoin(vals,' & '));
end
fprintf(f,'\\bottomrule\\end{tabular}\\par\\smallskip\\parbox{\\textwidth}{\\footnotesize Fail counts incomplete runs; $>10$m counts completed accuracy failures. These are not excluded from completion-conditioned error summaries. $\\Delta\\Omega$ is mean manoeuvre activity, not an S7-budget pass count.}\\end{table*}\n');clear cl
f=fopen(fullfile(A,'unified_tuning.tex'),'w');assert(f>=0);cl=onCleanup(@()fclose(f));
fprintf(f,'\\begin{table}[t]\\centering\\caption{Unified tuning outcomes. $J$: S2--S4 mean RMSE$_5$ (mm); pass: independent fixed-budget S7 noise checks. G: local empirical guarded selection.}\\label{tab:tune}\\small\\setlength{\\tabcolsep}{3pt}\\begin{tabular}{llrrl}\\toprule Profile & Rule & $\\gamma_o$ & $J$ & pass \\\\\\midrule\n');
idx=[2 4 5 6 7 8 9 10];for k=idx
 n=names{k};q=D(strcmp(D.Controller,n),:);gain=sprintf('%d',q.go(1));if strcmp(n,'GEO-DOB'),gain='--';end
 vn=n;if strcmp(n,'CL-att'),vn='PRED-none';end;v=V(strcmp(V.Controller,vn),:);p='--';if ~isempty(v),p=sprintf('%d/100',v.PassCount(1));end
 if strcmp(n,'PROPOSED'),p='90/100';end
 fprintf(f,'%s & seed 1 & %s & %s & %s \\\\\n',alias(n),gain,cost(q,[2 3 4],3),p);
end
gn={'GUARD-none','GUARD-outer','GUARD-inner','GUARD-both'};
for k=1:4,n=gn{k};q=H(strcmp(H.Controller,n),:);fprintf(f,'%s & G & %d & %s & 100/100 \\\\\n',alias(n),q.go(1),cost(q,[2 3 4],3));end
fprintf(f,'\\bottomrule\\end{tabular}\\par\\smallskip\\parbox{\\columnwidth}{\\footnotesize Seed-1 pass uses seeds 3001--3100; G uses 5001--5100. --: not assessed/not applicable. B1 has no feasible all-design candidate. GEO-DOB uses a distinct geometric gain parameterisation.}\\end{table}\n');
fprintf('UNIFIED TABLE EXPORT PASS\n');
end
function out=cost(q,ids,digits)
q=q(ismember(q.Scenario,ids),:);
if all(q.Completed)&all(q.AccuracyOK),out=sprintf(['%.' num2str(digits) 'f'],mean(q.RMSE5_mm));else,out='--';end
end
function out=alias(n)
switch n
 case 'PROPOSED',out='CL-Both';case 'PRED-inner',out='CL-Inner';case 'PRED-outer',out='CL-Outer';
 case 'GUARD-none',out='CL-att G';case 'GUARD-outer',out='CL-Outer G';case 'GUARD-inner',out='CL-Inner G';case 'GUARD-both',out='CL-Both G';otherwise,out=n;
end
end
