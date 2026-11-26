function review_sign_tests()
load('followup_montecarlo.mat','Tm');names={'CL-att','PRED-outer','PRED-inner','PRED-both','GEO-DOB'};rows={};
for b=1:2
 x=sortrows(Tm(Tm.Group==b&strcmp(Tm.Controller,'PROPOSED'),:),'Draw');p=zeros(5,1);z=cell(5,1);
 for k=1:5
  y=sortrows(Tm(Tm.Group==b&strcmp(Tm.Controller,names{k}),:),'Draw');assert(isequal(x.Draw,y.Draw));
  ok=x.Completed&y.Completed;d=y.RMSE5_mm(ok)-x.RMSE5_mm(ok);n=sum(d~=0);w=sum(d>0);
  if n==0,p(k)=1;else,p(k)=min(1,2*binocdf(min(w,n-w),n,.5));end
  z{k}={b,names{k},sum(ok),n,w,sum(d==0),p(k)};
 end
 [ps,ord]=sort(p);adj=zeros(5,1);v=0;
 for k=1:5,v=max(v,min(1,(6-k)*ps(k)));adj(ord(k))=v;end
 for k=1:5,rows(end+1,:)=[z{k} {adj(k)}];end
end
S=cell2table(rows,'VariableNames',{'Group','Alternative','CompletePairs','NontiedPairs','ProposedWins','Ties','p_sign','p_sign_Holm'});writetable(S,'paired_sign_tests.csv');disp(S);
end
