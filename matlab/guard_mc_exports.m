function guard_mc_exports()
T=readtable('guard_mc_summary.csv');folder=review_latex_dir();
f=fopen(fullfile(folder,'guard_mc_table.tex'),'w');assert(f>=0);cl=onCleanup(@()fclose(f));
fprintf(f,'\\begin{table}[t]\\centering\\caption{Guarded profiles: paired random-parameter tests, 50 draws per scenario. Failures are reported separately. Errors in mm; mean activity in rad/s.}\\label{tab:guard-mc}\\small\\setlength{\\tabcolsep}{3pt}\\begin{tabular}{llrrrr}\\toprule Base & Target & mean & median & P95 & mean $\\Delta\\Omega$ \\\\\\midrule\n');
for n=1:height(T)
 name=erase(string(T.Controller(n)),'GUARD-');sc=2;if T.Group(n)==2,sc=4;end
 fprintf(f,'S%d & %s & %.2f & %.2f & %.2f & %.2f \\\\\n',sc,name,T.Mean_mm(n),T.Median_mm(n),T.P95_mm(n),T.MeanDW(n));
end
fprintf(f,'\\bottomrule\\end{tabular}\\end{table}\n');clear cl
f=fopen(fullfile(folder,'guard_mc_details.tex'),'w');assert(f>=0);cl=onCleanup(@()fclose(f));
fprintf(f,'\\begin{table}[t]\\centering\\caption{Additional guarded-profile activity/failure statistics on 50 draws per scenario. P95 activity in rad/s; mean TV in $10^3$ rad/s$^2$.}\\label{tab:guard-mc-details}\\small\\setlength{\\tabcolsep}{3pt}\\begin{tabular}{llrrrr}\\toprule Base & Target & incomplete & $>10$m & P95 $\\Delta\\Omega$ & TV/$10^3$ \\\\\\midrule\n');
for n=1:height(T)
 name=erase(string(T.Controller(n)),'GUARD-');sc=2;if T.Group(n)==2,sc=4;end
 fprintf(f,'S%d & %s & %d & %d & %.2f & %.2f \\\\\n',sc,name,T.IncompleteN(n),T.AccuracyFailureN(n),T.P95DW(n),T.MeanTV(n)/1000);
end
fprintf(f,'\\bottomrule\\end{tabular}\\end{table}\n');
end
