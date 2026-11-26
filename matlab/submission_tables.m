function submission_tables()
% Regenerate the extended-comparison tables from this run's CSV, using MATLAB only.
T=readtable('extended_benchmark.csv');F=readtable('predictor_same_gain.csv');
Q=readtable('extended_mc_statistics.csv');load('gains.mat','P');
folder=review_latex_dir();if ~isfolder(folder),mkdir(folder);end
names={'PRED-none','PRED-outer','PRED-inner','PRED-both'};
lines=header('Same-gain predictor ablation: design cost on S2--S4 and full-run S7 activity.', ...
 'tab:predictor-fixed','lrrc','Target & $J$ (mm) & $\Delta\Omega_7$ & admissible');
for k=1:4
 z=F(strcmp(F.Controller,names{k}),:);act=z.DW(z.Scenario==7);
 mark='\times';if act<=P.budget,mark='\checkmark';end
 lines(end+1)=string(sprintf('%s & %s & %.3f & $%s$',display_name(names{k}),number(groupmean(z,[2 3 4])),act,mark))+"\\";
end
write_table(fullfile(folder,'extension_fixed_table.tex'),lines);
names{5}='GEO-DOB';
lines=header('Independently retuned targets and geometric/DOB comparator; position errors in mm. Invalid group means are omitted.', ...
 'tab:extended','lrrrr','Controller & Design & Eval6 & S8--S10 & $\Delta\Omega_7$');
for k=1:5
 z=T(strcmp(T.Controller,names{k}),:);act=z.DW(z.Scenario==7);
 lines(end+1)=string(sprintf('%s & %s & %s & %s & %.3f',display_name(names{k}), ...
 number(groupmean(z,[2 3 4])),number(groupmean(z,[1 5 6 8 9 10])),number(groupmean(z,[8 9 10])),act))+"\\";
end
write_table(fullfile(folder,'extension_retuned_table.tex'),lines);
lines=header('Paired MC against seed-1 CL-Both: complete pairs $n$, CL-Both wins $w$, survivor medians in mm and Holm-adjusted $p_H$.', ...
 'tab:extended-mc','clrrrr','Base & alternative & $n/w$ & PROP med. & alt. med. & $p_H$');
for k=1:height(Q)
 base='S2';if Q.Group(k)==2,base='S4';end
 lines(end+1)=string(sprintf('%s & %s & %d/%d & %.3f & %.3f & %s',base,display_name(Q.Alternative{k}), ...
 Q.CompletePairs(k),Q.ProposedWins(k),Q.ProposedMedian_mm(k),Q.AlternativeMedian_mm(k),pfmt(Q.p_Holm(k))))+"\\";
end
write_table(fullfile(folder,'extension_mc_table.tex'),lines);
fprintf('EXTENDED LATEX TABLES COMPLETE\n');
end
function y=groupmean(T,sc)
idx=ismember(T.Scenario,sc);assert(nnz(idx)==numel(sc));
y=NaN;if all(T.Completed(idx) & T.AccuracyOK(idx)),y=mean(T.RMSE5_mm(idx));end
end
function s=number(x)
s='---';if isfinite(x),s=sprintf('%.3f',x);end
end
function s=display_name(s)
s=strrep(s,'PRED-','');
end
function lines=header(caption,label,cols,heads)
lines=["\begin{table}[t]";"\centering";"\caption{"+string(caption)+"}\label{"+string(label)+"}"; ...
 "\small\setlength{\tabcolsep}{3.5pt}";"\begin{tabular}{"+string(cols)+"}\toprule";string(heads)+"\\\midrule"];
end
function write_table(fp,lines)
lines=[lines;"\bottomrule\end{tabular}\end{table}"];
fid=fopen(fp,'w');assert(fid>=0);cleanup=onCleanup(@()fclose(fid));
for k=1:numel(lines),fprintf(fid,'%s\n',char(lines(k)));end
end

function s=pfmt(p)
% p-value in LaTeX scientific notation when %.2g gives an exponent
s=sprintf('%.2g',p); k=strfind(s,'e-');
if ~isempty(k), s=sprintf('\\ensuremath{%s\\times10^{-%d}}',s(1:k-1),str2double(s(k+2:end))); end
end
