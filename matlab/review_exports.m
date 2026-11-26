function review_exports()
load('gains.mat','P');load('s7_multiseed.mat','Ts');names=unique(Ts.Controller,'stable');rows={};
for k=1:numel(names)
 x=Ts(strcmp(Ts.Controller,names{k}),:);n=height(x);w=sum(x.Admissible);lo=0;hi=1;
 if w>0,lo=betainv(.025,w,n-w+1);end
 if w<n,hi=betainv(.975,w+1,n-w);end
 l=Ts(strcmp(Ts.Controller,'LQR'),:);x=sortrows(x,'Seed');l=sortrows(l,'Seed');assert(isequal(x.Seed,l.Seed));
 rows(end+1,:)={names{k},x.go(1),n,median(x.DW7),prctile(x.DW7,95),min(x.DW7),max(x.DW7),w,100*lo,100*hi,median(x.DW7./l.DW7),sum(x.Completed&x.DW7<=1.05*l.DW7)};
end
Q=cell2table(rows,'VariableNames',{'Controller','go','N','MedianDW','P95DW','MinDW','MaxDW','PassCount','PassCIlo_percent','PassCIhi_percent','MedianPairedLQRRatio','PairedLQRPass'});
writetable(Q,'s7_multiseed_summary.csv');
load('extended_benchmark.mat','Te');load('geo_followup_evaluation.mat','Tgeo');oldgeo=Te(strcmp(Te.Controller,'GEO-DOB'),:);Te=Te(~strcmp(Te.Controller,'GEO-DOB'),:);
new=oldgeo;
for k=1:height(new)
 g=Tgeo(Tgeo.Group==0&Tgeo.Scenario==new.Scenario(k),:);
 new.RMSE5_mm(k)=g.RMSE5_mm;new.DW(k)=g.DW;new.TV(k)=g.TV;new.Completed(k)=g.Completed;new.AccuracyOK(k)=g.AccuracyOK;
 % Unmeasured diagnostic fields are explicitly unavailable, not stale.
 new.WSAT(k)=NaN;new.DHATP(k)=NaN;
end
Te=[Te;new];writetable(Te,'extended_benchmark.csv');
assert(isfile('predictor_same_gain.csv'),'Missing current-run same-gain CSV');
copyfile('followup_montecarlo.csv','extended_montecarlo.csv');
submission_plots();submission_tables();
load('geo_followup_design.mat','Tg','geo','best');
g=Tgeo(Tgeo.Group==0&ismember(Tgeo.Scenario,[2 3 4]),:);assert(abs(mean(g.RMSE5_mm)-1000*best)<1e-7);
figure('Visible','off','Color','w');[u,~,idx]=unique(Tg.ReferenceTau_s);j=accumarray(idx,Tg.J_mm,[],@min);semilogx(1000*u,j,'o-');grid on;xlabel('Reference-filter constant (ms)');ylabel('Best admissible design RMSE (mm)');
exportgraphics(gcf,'arXiv_output/figures/geo_boundary_audit.pdf','ContentType','vector');exportgraphics(gcf,'arXiv_output/figures/geo_boundary_audit.png','Resolution',180);close(gcf);
assert(height(Ts)==900 && height(Te)==120,'Unexpected shape');
load('followup_montecarlo.mat','Tm');assert(height(Tm)==600);
assert(all(Ts.Completed),'S7 sensitivity contained incomplete run');
load('extended_controllers.mat','CC');geo.predict_outer=true;geo.predict_inner=true;CC(end)=orderfields(geo,CC(1));save('review_selected_controllers.mat','CC','P');
save('review_integrity.mat','Q','Te','Tm','geo');
review_sign_tests();fprintf('EXPORTS AND INTEGRITY PASS\n');
end
