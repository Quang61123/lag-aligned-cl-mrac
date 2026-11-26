function submission_statistics(T)
names={'CL-att','PRED-outer','PRED-inner','PRED-both','GEO-DOB'};rows={};
for b=1:2
 x=T(T.Group==b & strcmp(T.Controller,'PROPOSED'),:);x=sortrows(x,'Draw');
 pp=nan(5,1);data=cell(5,1);
 for k=1:5
  y=T(T.Group==b & strcmp(T.Controller,names{k}),:);y=sortrows(y,'Draw');
  assert(isequal(x.Draw,y.Draw) && isequal(x.Seed,y.Seed),'Unpaired MC');
  ok=x.Completed & y.Completed;d=y.RMSE5_mm(ok)-x.RMSE5_mm(ok);
  if nnz(ok)>5 && any(d~=0),pp(k)=signrank(d);elseif nnz(ok)>5,pp(k)=1;end
  dn=d(d~=0);r=0;if ~isempty(dn),rk=tiedrank(abs(dn));r=sum(sign(dn).*rk)/sum(rk);end
  data{k}={b,names{k},nnz(ok),nnz(d>0),sum(~x.Completed),sum(~y.Completed), ...
   sum(x.Completed & ~x.AccuracyOK),sum(y.Completed & ~y.AccuracyOK),median(x.RMSE5_mm(x.Completed)), ...
   median(y.RMSE5_mm(y.Completed)),mean(x.RMSE5_mm(x.Completed)), ...
   mean(y.RMSE5_mm(y.Completed)),pp(k),r};
 end
 [ps,ord]=sort(pp);adj=nan(5,1);m=nnz(isfinite(ps));last=0;
 for z=1:m,last=max(last,min(1,(m-z+1)*ps(z)));adj(ord(z))=last;end
 for k=1:5,rows(end+1,:)=[data{k},{adj(k)}];end
end
R=cell2table(rows,'VariableNames',{'Group','Alternative','CompletePairs','ProposedWins', ...
 'ProposedFailures','AlternativeFailures','ProposedAccuracyFailures','AlternativeAccuracyFailures', ...
 'ProposedMedian_mm','AlternativeMedian_mm','ProposedMean_mm','AlternativeMean_mm','p_raw','RankBiserial','p_Holm'});
writetable(R,'extended_mc_statistics.csv');disp(R);
end
