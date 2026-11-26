function submission_plots()
if ~isfolder('arXiv_output/figures'),mkdir('arXiv_output/figures');end
T=readtable('extended_benchmark.csv');F=readtable('predictor_same_gain.csv');
names={'PRED-none','PRED-outer','PRED-inner','PRED-both','GEO-DOB'};scs={[2 3 4],[1 5 6 8 9 10],[8 9 10]};
Y=nan(5,3);
for k=1:5,for g=1:3
 idx=strcmp(T.Controller,names{k}) & ismember(T.Scenario,scs{g});
 if all(T.Completed(idx) & T.AccuracyOK(idx)),Y(k,g)=mean(T.RMSE5_mm(idx));end
end,end
f=figure('Visible','off','Units','inches','Position',[1 1 7 3.6]);bar(Y);
set(gca,'XTick',1:5,'XTickLabel',{'None','Outer','Inner','Both','GEO-DOB'},'FontSize',10);
ylabel('Position RMSE after 5 s (mm)');grid on;
legend({'Design S2-S4','Six evaluation scenarios','Held-out S8-S10'},'Location','northoutside','Orientation','horizontal');
exportgraphics(f,'arXiv_output/figures/extended_retuned.pdf','ContentType','vector');
exportgraphics(f,'arXiv_output/figures/extended_retuned.png','Resolution',180);close(f);
M=readtable('extended_montecarlo.csv');mcNames={'CL-att','PROPOSED','PRED-outer','PRED-inner','GEO-DOB'};
f=figure('Visible','off','Units','inches','Position',[1 1 7 3.5]);tiledlayout(1,2,'TileSpacing','compact');
for b=1:2
 nexttile;hold on;
 for k=1:5
  x=M.RMSE5_mm(M.Group==b & strcmp(M.Controller,mcNames{k}) & M.Completed);
  boxchart(k*ones(size(x)),x,'BoxWidth',.6);
 end
 set(gca,'YScale','log','XTick',1:5,'XTickLabel',{'CL-att','PROP','Outer','Inner','GEO'},'FontSize',9);
 grid on;ylabel('Position RMSE after 5 s (mm)');
 if b==1,title('S2 + noise');else,title('S4 + noise');end
end
exportgraphics(f,'arXiv_output/figures/extended_mc.pdf','ContentType','vector');
exportgraphics(f,'arXiv_output/figures/extended_mc.png','Resolution',180);close(f);
end
