function guard_montecarlo()
diary('guard_montecarlo.log');cl=onCleanup(@()diary('off'));
load('guard_selected_controllers.mat','P','selected');load('montecarlo_v2.mat','D');signature=validation_source_signature();
pool=gcp('nocreate');if isempty(pool),pool=parpool('Processes',min(6,feature('numcores')));end
updateAttachedFiles(pool);
nj=4*numel(D);rows=cell(nj,1);
parfor n=1:nj
 k=mod(n-1,4)+1;j=floor((n-1)/4)+1;d=D(j);
 Pn=comparison_params(P,selected(k));Pn.tau_m=d.tm;
 o=sim_run(Pn,selected(k),d.S,d.seed);m=metrics(o,d.S);
 rows{n}=struct('Draw',j,'Group',d.b,'Controller',selected(k).name,'Seed',d.seed,'RMSE5_mm',1000*m.RMSE5,'DW',m.DW,'TV',m.TV,'Completed',o.completed,'AccuracyOK',o.completed&&m.RMSE5<=10);
 if mod(n,20)==0,fprintf('MC job %d / %d complete\n',n,nj);end
end
T=struct2table(vertcat(rows{:}));writetable(T,'guard_montecarlo.csv');save('guard_montecarlo.mat','T','P','D','selected','signature');
summary={};pairs={};rng(88009,'twister');
for b=1:2
 for k=1:4
  x=sortrows(T(T.Group==b&strcmp(T.Controller,selected(k).name),:),'Draw');ok=x.Completed;v=x.RMSE5_mm(ok);
  summary(end+1,:)={b,selected(k).name,numel(v),sum(~ok),sum(x.Completed&~x.AccuracyOK),mean(v),median(v),prctile(v,95),mean(x.DW(ok)),prctile(x.DW(ok),95),mean(x.TV(ok))};
 end
 x=sortrows(T(T.Group==b&strcmp(T.Controller,selected(4).name),:),'Draw');
 pv=zeros(1,3);tmp=cell(3,1);
 for k=1:3
  y=sortrows(T(T.Group==b&strcmp(T.Controller,selected(k).name),:),'Draw');assert(isequal(x.Draw,y.Draw));ok=x.Completed&y.Completed;
  dd=x.RMSE5_mm(ok)-y.RMSE5_mm(ok);n=numel(dd);boots=mean(dd(randi(n,n,10000)),1);ci=prctile(boots,[2.5 97.5]);
  pv(k)=signrank(dd);tmp{k}={b,selected(k).name,n,sum(dd<0),mean(dd),ci(1),ci(2),pv(k)};
 end
 [v,ix]=sort(pv);adj=cummax(min(1,v.*(3:-1:1)));ph=zeros(1,3);ph(ix)=adj;
 for k=1:3,pairs(end+1,:)=[tmp{k} {ph(k)}];end
end
S=cell2table(summary,'VariableNames',{'Group','Controller','CompletedN','IncompleteN','AccuracyFailureN','Mean_mm','Median_mm','P95_mm','MeanDW','P95DW','MeanTV'});
B=cell2table(pairs,'VariableNames',{'Group','Alternative','Pairs','BothWins','MeanDiff_BothMinusAlt_mm','MeanCIlo','MeanCIhi','pRaw','pHolm'});
writetable(S,'guard_mc_summary.csv');writetable(B,'guard_mc_pairs.csv');save('guard_mc_statistics.mat','S','B');fprintf('GUARD MC COMPLETE %s\n',char(datetime('now')));
end
