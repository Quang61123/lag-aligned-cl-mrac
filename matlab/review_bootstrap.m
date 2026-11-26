function review_bootstrap(T)
rng(88008,'twister');rows={};names={'CL-att','PRED-outer','PRED-inner','GEO-DOB'};
for b=1:2
 x=sortrows(T(T.Group==b&strcmp(T.Controller,'PROPOSED'),:),'Draw');
 for k=1:numel(names)
  y=sortrows(T(T.Group==b&strcmp(T.Controller,names{k}),:),'Draw');assert(isequal(x.Draw,y.Draw));
  ok=x.Completed&y.Completed;d=x.RMSE5_mm(ok)-y.RMSE5_mm(ok);n=numel(d);
  samples=d(randi(n,n,10000));bm=mean(samples,1);bd=median(samples,1);ci=prctile(bm,[2.5 97.5]);cm=prctile(bd,[2.5 97.5]);
  xp=x.RMSE5_mm(x.Completed);yp=y.RMSE5_mm(y.Completed);
  rows(end+1,:)={b,names{k},n,mean(d),ci(1),ci(2),median(d),cm(1),cm(2),prctile(xp,90),prctile(yp,90),prctile(xp,95),prctile(yp,95),sum(~x.Completed),sum(~y.Completed)};
 end
end
B=cell2table(rows,'VariableNames',{'Group','Alternative','Pairs','MeanDiff_PROPminusALT_mm','MeanCIlo','MeanCIhi','MedianPairedDiff_mm','MedianCIlo','MedianCIhi','PROPP90','ALTP90','PROPP95','ALTP95','PROPIncomplete','ALTIncomplete'});
writetable(B,'paired_bootstrap.csv');save('paired_bootstrap.mat','B');
end
