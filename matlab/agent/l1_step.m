function [Wc,xc,aux]=l1_step(xc,y,ref,P,C)
%L1_STEP  L1 adaptive augmentation of the nominal LQR cascade, both loops.
%   Piecewise-constant L1 adaptation (sampling period = controller period) with
%   first-order state predictors on v and w driven by the realized inputs:
%   specific force from the measured attitude and the thrust of the nominal motor
%   predictor, and angular acceleration from the predicted torque (as in
%   ctrl_step.m / geo_dob_step.m).  The adaptive inputs are low-pass filtered:
%       u   = nu_o + C_o(s)(-sigma_o),  C_o = wo/(s+wo)
%       alpha = nu_i + C_i(s)(-sigma_i), C_i = wi/(s+wi)
%   nu_o, nu_i: LQR virtual controls with proportional gains scaled by C.l1_scale
%   (derivative by its square root).  Predictor poles a_o = C.l1_as, a_i = 5 a_o.
%   xc slots: vf (v predictor), wf (w predictor), uof / uif (filtered adaptive
%   inputs), Omh (motor predictor).  Uses measured p,v,q,w only.
dt=P.dt; ix=P.ix; s=C.l1_scale; ao=C.l1_as; ai=5*C.l1_as;
p=y(1:3); v=y(4:6); q=y(7:10)/norm(y(7:10)); w=y(11:13);
pd=ref(1:3); vd=ref(4:6); ad=ref(7:9); psid=ref(10); R=quat2R(q);
vh=xc(ix.vf(1):ix.vf(2)); wh=xc(ix.wf(1):ix.wf(2));
uad=xc(ix.uof(1):ix.uof(2)); aad=xc(ix.uif(1):ix.uif(2));
% ---- outer loop
nu=ad-s*P.Ko(1)*(p-pd)-sqrt(s)*P.Ko(2)*(v-vd);
u=nu+uad;
F=P.m0*(u+[0;0;P.g]); F(3)=max(F(3),0.2*P.m0*P.g);
Fxy=norm(F(1:2)); Fmax=tan(P.tilt_max)*F(3);
if Fxy>Fmax, F(1:2)=F(1:2)*Fmax/Fxy; end
ulim=F/P.m0-[0;0;P.g]; T=F'*R(:,3);
b3=F/norm(F); b1c=[cos(psid);sin(psid);0];
b2=cross(b3,b1c); b2=b2/norm(b2); b1=cross(b2,b3); qd=R2quat([b1 b2 b3]);
% ---- inner loop
eR=qerr(qd,q);
nuw=-s*P.Ki(1)*eR-sqrt(s)*P.Ki(2)*w;
alpha=nuw+aad;
tau=P.J0*alpha+cross(w,P.J0*w);
O2=P.Minv*[T;tau]; Wc=sqrt(min(max(O2,0),P.wmax^2));
% ---- L1 adaptation (piecewise constant) and predictors
Omh=xc(ix.Omh(1):ix.Omh(2));
ueff=R(:,3)*P.k*sum(Omh.^2)/P.m0-[0;0;P.g];
aeff=P.J0\(P.M(2:4,:)*(Omh.^2)-cross(w,P.J0*w));
eo=exp(-ao*dt); ei=exp(-ai*dt);
sig_o=-(ao*eo/(1-eo))*(vh-v);
sig_i=-(ai*ei/(1-ei))*(wh-w);
xc(ix.vf(1):ix.vf(2))=v+eo*(vh-v)+(1-eo)/ao*(ueff+sig_o);
xc(ix.wf(1):ix.wf(2))=w+ei*(wh-w)+(1-ei)/ai*(aeff+sig_i);
xc(ix.uof(1):ix.uof(2))=uad+dt*C.l1_wo*(-sig_o-uad);
xc(ix.uif(1):ix.uif(2))=aad+dt*C.l1_wi*(-sig_i-aad);
xc(ix.Omh(1):ix.Omh(2))=Omh+dt/P.tau_m0*(Wc-Omh);
aux=[ulim; uad; alpha; aad; T; p-pd; eR; eR];
end

function e=qerr(qa,qb)
qe=quatmul([qa(1);-qa(2:4)],qb);
if qe(1)<0, qe=-qe; end
e=2*qe(2:4);
end
