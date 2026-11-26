function unified_figures()
A=review_latex_dir();out=fullfile(A,'figures');if ~isfolder(out),mkdir(out);end
T=readtable('unified_mc_rows.csv');D=readtable('extended_benchmark.csv');G=readtable('guard_benchmark.csv');
f=figure('Visible','off','Position',[100 100 1100 420]);tiledlayout(1,2,'TileSpacing','compact');
names={'CL-att','PRED-inner','PROPOSED','GUARD-inner','GUARD-both','GEO-DOB'};
labels={'CL-att','Inner S','Both S','Inner G','Both G','GEO'};
for b=1:2
 nexttile;hold on
 for k=1:numel(names)
  q=T(T.Group==b&strcmp(T.Controller,names{k})&logical(T.Completed),:);
  boxchart(repmat(k,height(q),1),q.RMSE5_mm,'BoxWidth',.5);
 end
 set(gca,'YScale','log','XTick',1:numel(names),'XTickLabel',labels,'FontSize',11);xtickangle(25);grid on
 ylabel('Position RMSE after 5 s (mm)');title(sprintf('S%d + noise',2+2*(b-1)));
end
exportgraphics(f,fullfile(out,'unified_mc.pdf'),'ContentType','vector');close(f)
f=figure('Visible','off','Position',[100 100 900 420]);vals=zeros(5,2);nn={'PRED-inner','PROPOSED','GUARD-inner','GUARD-both','GEO-DOB'};
for k=1:numel(nn)
 if startsWith(nn{k},'GUARD'),q=G(strcmp(G.Controller,nn{k}),:);else,q=D(strcmp(D.Controller,nn{k}),:);end
 vals(k,:)=[mean(q.RMSE5_mm(ismember(q.Scenario,[2 3 4]))),mean(q.RMSE5_mm(ismember(q.Scenario,[1 5 6 8 9 10])))];
end
bar(vals);ylim([0 1.15*max(vals(:))]);set(gca,'XTickLabel',{'CL-Inner S','CL-Both S','CL-Inner G','CL-Both G','GEO-DOB'},'FontSize',11);ylabel('Mean position RMSE (mm)');legend('Design S2-S4','Six evaluation scenarios','Location','northwest');grid on
exportgraphics(f,fullfile(out,'unified_deterministic.pdf'),'ContentType','vector');close(f)
f=figure('Visible','off','Position',[100 100 480 320]);q=readtable('predictor_same_gain.csv');q=q(q.Scenario==7,:);v=q.DW;bar(v);hold on;c=load('gains.mat','P');yline(c.P.budget,'--r','S7 budget');set(gca,'XTickLabel',{'CL-att','CL-Outer','CL-Inner','CL-Both'},'FontSize',12);ylabel('S7 activity (rad/s)');title('Same gain: \gamma_o = 2560');grid on
exportgraphics(f,fullfile(out,'unified_factorial.pdf'),'ContentType','vector');close(f)
end
