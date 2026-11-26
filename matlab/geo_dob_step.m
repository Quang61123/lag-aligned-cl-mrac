function [Wc,xc,aux]=geo_dob_step(xc,y,ref,P,C)
% SO(3) geometric attitude PD with derivative-free first-order DOB.
% Explicit benchmark variant, not a reproduction of a published DOB theorem.
% Body-rate transport and desired-rate feedforward follow geometric tracking.
% Uses measured p,v,q,w and nominal rotor predictor; no true plant states.
scale=1;tauRate=.02;
if isfield(C,'geo_scale'),scale=C.geo_scale;end
if isfield(C,'geo_rate_tau'),tauRate=C.geo_rate_tau;end
dt=P.dt;assert(tauRate>=dt,'Reference filter period must be at least the controller step'); ix=P.ix; p=y(1:3); v=y(4:6); q=y(7:10)/norm(y(7:10)); w=y(11:13);
pd=ref(1:3);vd=ref(4:6);ad=ref(7:9);psi=ref(10);R=quat2R(q);
vf=xc(ix.vf(1):ix.vf(2)); uf=xc(ix.uof(1):ix.uof(2));
wf=xc(ix.wf(1):ix.wf(2)); af=xc(ix.uif(1):ix.uif(2));
dh=(v-vf)/C.tauf-uf; di=(w-wf)/C.tauf-af;
dh=max(min(dh,C.rlim),-C.rlim);di=max(min(di,10*C.rlim),-10*C.rlim);
uad=-C.kr*dh; u=ad-scale*P.Ko(1)*(p-pd)-sqrt(scale)*P.Ko(2)*(v-vd)+uad;
F=P.m0*(u+[0;0;P.g]);F(3)=max(F(3),0.2*P.m0*P.g);
Fxy=norm(F(1:2));Fmax=tan(P.tilt_max)*F(3);
if Fxy>Fmax,F(1:2)=F(1:2)*Fmax/Fxy;end
ulim=F/P.m0-[0;0;P.g];T=F'*R(:,3);b3=F/norm(F);
b1c=[cos(psi);sin(psi);0];b2=cross(b3,b1c);b2=b2/norm(b2);Rd=[cross(b2,b3),b2,b3];qd=R2quat(Rd);
Rprev=quat2R(xc(ix.qm(1):ix.qm(2)));wdold=xc(ix.wm(1):ix.wm(2));
if xc(ix.cnt(1))==0
 wd=zeros(3,1);wdd=zeros(3,1);
else
 D=Rd'*(Rd-Rprev)/dt;wdraw=vee(0.5*(D-D'));
 wd=wdold+dt/tauRate*(wdraw-wdold);
 accold=xc(ix.Phif(1):ix.Phif(1)+2);
 wdd=accold+dt/tauRate*((wd-wdold)/dt-accold);
end
E=Rd'*R-R'*Rd;eR=0.5*vee(E);ew=w-R'*Rd*wd;
aad=-C.kri*di;
alpha=-scale*P.Ki(1)*eR-sqrt(scale)*P.Ki(2)*ew ...
 -cross(w,R'*Rd*wd)+R'*Rd*wdd+aad;
tau=P.J0*alpha+cross(w,P.J0*w);
O2=P.Minv*[T;tau];Wc=sqrt(min(max(O2,0),P.wmax^2));
Omh=xc(ix.Omh(1):ix.Omh(2));
ueff=R(:,3)*P.k*sum(Omh.^2)/P.m0-[0;0;P.g];
aeff=P.J0\(P.M(2:4,:)*Omh.^2-cross(w,P.J0*w));
xc(ix.vf(1):ix.vf(2))=vf+dt/C.tauf*(v-vf);
xc(ix.uof(1):ix.uof(2))=uf+dt/C.tauf*(ueff-uf);
xc(ix.wf(1):ix.wf(2))=wf+dt/C.tauf*(w-wf);
xc(ix.uif(1):ix.uif(2))=af+dt/C.tauf*(aeff-af);
xc(ix.Omh(1):ix.Omh(2))=Omh+dt/P.tau_m0*(Wc-Omh);
xc(ix.Phif(1):ix.Phif(1)+2)=wdd;
xc(ix.qm(1):ix.qm(2))=qd;xc(ix.wm(1):ix.wm(2))=wd;xc(ix.cnt(1))=1;
aux=[ulim;uad;alpha;aad;T;p-pd;eR;eR];
end
function v=vee(A)
v=[A(3,2);A(1,3);A(2,1)];
end
