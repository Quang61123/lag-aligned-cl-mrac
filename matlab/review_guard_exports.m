function review_guard_exports()
load('gains.mat','P');load('guard_validation.mat','Tv');load('guard_benchmark.mat','Tb');load('guard_selected_controllers.mat','Q','selected');
baseline=load('robust_validation.mat','Tv');L=sortrows(baseline.Tv(strcmp(baseline.Tv.Controller,'LQR'),:),'Seed');
rows={};
for k=1:height(Q)
 n=Q.Controller{k};x=Tv(strcmp(Tv.Controller,n),:);z=Tb(strcmp(Tb.Controller,n),:);w=sum(x.Admissible);N=height(x);
 lo=0;hi=1;if w>0,lo=betainv(.025,w,N-w+1);end;if w<N,hi=betainv(.975,w+1,N-w);end
 x=sortrows(x,'Seed');assert(isequal(x.Seed,L.Seed));ratio=median(x.DW7./L.DW7);relativePass=sum(x.Completed&x.DW7<=1.05*L.DW7);
 d=avg(z,[2 3 4]);h=avg(z,[8 9 10]);e=avg(z,[1 5 6 8 9 10]);
 assert(abs(d-Q.J_mm(k))<1e-7,'Cached design cost changed');
 rows(end+1,:)={n,Q.go(k),d,e,h,Q.TrainingBound(k),w,N,100*lo,100*hi,median(x.DW7),prctile(x.DW7,95),ratio,relativePass};
end
U=cell2table(rows,'VariableNames',{'Controller','go','Design_mm','Eval6_mm','Heldout_mm','TrainingBound','ValidationPass','ValidationN','PassCIlo_percent','PassCIhi_percent','MedianValidationDW','P95ValidationDW','MedianPairedLQRRatio','PairedLQRPass'});
writetable(U,'guard_summary.csv');assert(height(Tb)==40&&height(Tv)==400);
folder=review_latex_dir();fid=fopen(fullfile(folder,'review_guard_table.tex'),'w');assert(fid>=0);cleanup=onCleanup(@()fclose(fid));
fprintf(fid,'\\begin{table}[t]\\centering\\caption{Conservative gain-selection sensitivity: the maximum of training activity and mean plus three standard deviations must satisfy the original S7 budget; 100 different seeds validate each selected target. Errors in mm.}\\label{tab:guard-selection}\\small\\setlength{\\tabcolsep}{3pt}\\begin{tabular}{lrrrr}\\toprule Target & $\\gamma_o$ & Design & S8--S10 & pass \\\\\\midrule\n');
for k=1:height(U),fprintf(fid,'%s & %g & %.3f & %.3f & %d/100 \\\\\n',strrep(U.Controller{k},'GUARD-',''),U.go(k),U.Design_mm(k),U.Heldout_mm(k),U.ValidationPass(k));end
fprintf(fid,'\\bottomrule\\end{tabular}\\end{table}\n');
save('guard_integrity.mat','U','P','selected');
v=ver;save('environment_followup.mat','v');writetable(struct2table(v),'environment_followup.csv');
fprintf('GUARD EXPORTS AND INTEGRITY PASS\n');disp(U);
end
function x=avg(T,s)
q=ismember(T.Scenario,s);assert(nnz(q)==numel(s));
x=NaN;if all(T.Completed(q)&T.AccuracyOK(q)),x=mean(T.RMSE5_mm(q));end
end
