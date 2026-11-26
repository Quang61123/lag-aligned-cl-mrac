function agent_stage_excitation()
%AGENT_STAGE_EXCITATION  T5: excitation of the composite memories and weight motion.
%   Guarded CL-att, CL-Inner and CL-Both profiles on S2 and S4 (seed 1). Logs every
%   10 ms: lambda_min(Q_o), lambda_min(Q_i), ||W(t)-W(t-1 s)||_F for both loops, and
%   the tracking-error norm.  Same plant/controller code as sim_run.m.
diary('agent_stage_excitation.log'); cl=onCleanup(@()diary('off'));
s=load('guard_selected_controllers.mat','selected','P'); P=s.P; sel=s.selected([1 3 4]);
cases=[kron(1:3,[1 1]); repmat([2 4],1,3)]'; out=cell(size(cases,1),1);
parfor n=1:size(cases,1)
 out{n}=run_one(P,sel(cases(n,1)),scenario_def(cases(n,2)));
end
L=struct('Controller',{},'Scenario',{},'t',{},'lamQo',{},'lamQi',{},'dWo',{},'dWi',{},'e',{},'rankQo',{},'rankQi',{},'maxQo',{},'maxQi',{});
for n=1:size(cases,1), r=out{n}; r.Controller=sel(cases(n,1)).name; r.Scenario=cases(n,2); L(end+1)=orderfields(r,L); end %#ok<AGROW>
rows={};
for n=1:numel(L)
 i5=L(n).t>5;
 rows(end+1,:)={L(n).Controller,L(n).Scenario,median(L(n).lamQo(i5)),max(L(n).lamQo(i5)),median(L(n).lamQi(i5)),max(L(n).lamQi(i5)), ...
   median(L(n).dWo(i5)),median(L(n).dWi(i5)),mean(L(n).lamQo(i5)>1e-3),mean(L(n).lamQi(i5)>1e-3), ...
   median(L(n).rankQo(i5)),max(L(n).rankQo(i5)),median(L(n).rankQi(i5)),max(L(n).rankQi(i5)),median(L(n).maxQo(i5)),median(L(n).maxQi(i5)),max(L(n).dWo(i5)),max(L(n).dWi(i5))}; %#ok<AGROW>
end
X=cell2table(rows,'VariableNames',{'Controller','Scenario','MedLamQo','MaxLamQo','MedLamQi','MaxLamQi','MedDWo','MedDWi','FracLamQoAbove1e3','FracLamQiAbove1e3','MedRankQo','MaxRankQo','MedRankQi','MaxRankQi','MedMaxQo','MedMaxQi','MaxDWo','MaxDWi'});
disp(X); writetable(X,'agent_excitation_summary.csv'); save('agent_excitation.mat','L','X');
TS=table(); for n=1:numel(L), k=numel(L(n).t); TS=[TS; table(repmat({L(n).Controller},k,1),repmat(L(n).Scenario,k,1),L(n).t,L(n).lamQo,L(n).lamQi,L(n).dWo,L(n).dWi,L(n).e,L(n).rankQo,L(n).rankQi,L(n).maxQo,L(n).maxQi,'VariableNames',{'Controller','Scenario','t','lamQo','lamQi','dWo','dWi','e','rankQo','rankQi','maxQo','maxQi'})]; end %#ok<AGROW>
writetable(TS,'agent_excitation_timeseries.csv');
end

function r=run_one(P,C,S)
dt=P.dt; N=round(S.T/dt); dec=round(0.01/dt); ix=P.ix;
x=init_state(P,S); xc=ctrl_init(P,C,S); nz=noise_seq(P,S,1,N);
nl=floor(N/dec)+1; t=nan(nl,1); lo=t; li=t; dwo=t; dwi=t; e=t; ro=t; ri=t; xo=t; xi=t; Wo_hist=zeros(P.no*3,nl); Wi_hist=zeros(P.ni*3,nl); j=0;
for k=0:N-1
 tt=k*dt; [pd,vd,ad,psid]=traj_ref(tt,S.traj); y=measure(x,nz(:,k+1));
 [Wc,xc]=ctrl_step(xc,y,[pd;vd;ad;psid],P,C);
 if mod(k,dec)==0
  j=j+1; t(j)=tt; Qo=reshape(xc(ix.Qo(1):ix.Qo(2)),P.no,P.no); Qi=reshape(xc(ix.Qi(1):ix.Qi(2)),P.ni,P.ni);
  eo=eig((Qo+Qo')/2); ei=eig((Qi+Qi')/2); lo(j)=min(eo); li(j)=min(ei); ro(j)=sum(eo>1e-3*max(eo)); ri(j)=sum(ei>1e-3*max(ei)); xo(j)=max(eo); xi(j)=max(ei);
  Wo_hist(:,j)=xc(ix.Wo(1):ix.Wo(2)); Wi_hist(:,j)=xc(ix.Wi(1):ix.Wi(2)); e(j)=norm(x(1:3)-pd);
  if j>100, dwo(j)=norm(Wo_hist(:,j)-Wo_hist(:,j-100)); dwi(j)=norm(Wi_hist(:,j)-Wi_hist(:,j-100)); end
 end
 f=@(xx) plant_deriv(xx,Wc,tt,P,S.sc); k1=f(x); k2=f(x+dt/2*k1); k3=f(x+dt/2*k2); k4=f(x+dt*k3);
 x=x+dt/6*(k1+2*k2+2*k3+k4); x(7:10)=x(7:10)/norm(x(7:10));
end
r=struct('t',t(1:j),'lamQo',lo(1:j),'lamQi',li(1:j),'dWo',dwo(1:j),'dWi',dwi(1:j),'e',e(1:j),'rankQo',ro(1:j),'rankQi',ri(1:j),'maxQo',xo(1:j),'maxQi',xi(1:j));
end
