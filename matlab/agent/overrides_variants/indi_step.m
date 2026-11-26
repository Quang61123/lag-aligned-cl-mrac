function [Wc,xc,aux]=indi_step(xc,y,ref,P,C)
%INDI_STEP  Incremental nonlinear dynamic inversion (INDI) cascade benchmark, both loops.
%   Uses the thrust-vector/attitude construction, tilt limit, allocation, measured
%   attitude and nominal motor predictor of ctrl_step.m and geo_dob_step.m.
%   Accelerations are not measured: v and w are differentiated by the first-order
%   filter (s/(tauf s+1)), and the realized specific force (measured attitude, thrust
%   of the nominal motor predictor) and the realized torque (predictor) pass through
%   the same filter (synchronization).  Increments:
%       u   = u_eff,f + (nu_o - a_f)          (translational, m/s^2)
%       tau = tau_eff,f + J0 (nu_i - wdot_f)  (rotational, N m)
%   nu_o, nu_i are the LQR virtual controls of ctrl_step with gains scaled by
%   C.indi_po / C.indi_pi (proportional) and their square roots (derivative).
%   No increment limit is applied; the rotor-speed saturation is the only limit.
%   Option: with C.indi_rpm = 1 and y(14:17) = measured rotor speeds
%   (agent_r4_sim.m), the realized force/torque use the measurement instead of
%   the nominal motor predictor (INDI-RPM).
%   Option: C.indi_ord = 2 replaces the first-order filters by the
%   second-order low-pass H(s) = wc^2/(s^2 + 2 zeta wc s + wc^2), zeta = 0.707, wc = 2 pi C.indi_fc,
%   applied identically to v, w, the realized specific force and the realized torque; the
%   filtered derivatives of v and w are the second filter states. The second states use the
%   first 12 slots of ix.Wo (NN weights, unused by INDI). Without indi_ord: unchanged.
%   xc slots: vf, uof (filtered realized acceleration), wf, uif (filtered realized
%   torque), Omh (motor predictor).  Uses measured p,v,q,w only.
dt=P.dt; ix=P.ix; so=C.indi_po; si=C.indi_pi; tf_=C.tauf;
p=y(1:3); v=y(4:6); q=y(7:10)/norm(y(7:10)); w=y(11:13);
pd=ref(1:3); vd=ref(4:6); ad=ref(7:9); psid=ref(10); R=quat2R(q);
vf=xc(ix.vf(1):ix.vf(2)); uf=xc(ix.uof(1):ix.uof(2));
wf=xc(ix.wf(1):ix.wf(2)); tf=xc(ix.uif(1):ix.uif(2));
o2=isfield(C,'indi_ord') && C.indi_ord==2;
if o2
    j0=ix.Wo(1); s2=xc(j0:j0+11); dvf=s2(1:3); duf=s2(4:6); dwf=s2(7:9); dtf=s2(10:12);
    af=dvf; wdf=dwf;
else
    af=(v-vf)/tf_; wdf=(w-wf)/tf_;
end
% ---- outer loop
nu=ad-so*P.Ko(1)*(p-pd)-sqrt(so)*P.Ko(2)*(v-vd);
u=uf+(nu-af);
F=P.m0*(u+[0;0;P.g]); F(3)=max(F(3),0.2*P.m0*P.g);
Fxy=norm(F(1:2)); Fmax=tan(P.tilt_max)*F(3);
if Fxy>Fmax, F(1:2)=F(1:2)*Fmax/Fxy; end
ulim=F/P.m0-[0;0;P.g]; T=F'*R(:,3);
b3=F/norm(F); b1c=[cos(psid);sin(psid);0];
b2=cross(b3,b1c); b2=b2/norm(b2); b1=cross(b2,b3); qd=R2quat([b1 b2 b3]);
% ---- inner loop
eR=qerr(qd,q);
nuw=-si*P.Ki(1)*eR-sqrt(si)*P.Ki(2)*w;
tau=tf+P.J0*(nuw-wdf);
O2=P.Minv*[T;tau]; Wc=sqrt(min(max(O2,0),P.wmax^2));
% ---- filters and motor predictor
Omh=xc(ix.Omh(1):ix.Omh(2));
Omr=Omh; if isfield(C,'indi_rpm') && C.indi_rpm==1 && numel(y)>=17, Omr=y(14:17); end   % measured rotor speeds (INDI-RPM)
ueff=R(:,3)*P.k*sum(Omr.^2)/P.m0-[0;0;P.g];
tauh=P.M(2:4,:)*(Omr.^2);
if o2
    wc=2*pi*C.indi_fc; z=0.707;                    % semi-implicit Euler of x1'=x2, x2'=wc^2(u-x1)-2 z wc x2
    [vf,dvf]=lp2(vf,dvf,v,wc,z,dt); [uf,duf]=lp2(uf,duf,ueff,wc,z,dt);
    [wf,dwf]=lp2(wf,dwf,w,wc,z,dt); [tf,dtf]=lp2(tf,dtf,tauh,wc,z,dt);
    xc(ix.vf(1):ix.vf(2))=vf; xc(ix.uof(1):ix.uof(2))=uf; xc(ix.wf(1):ix.wf(2))=wf; xc(ix.uif(1):ix.uif(2))=tf;
    xc(j0:j0+11)=[dvf;duf;dwf;dtf];
else
xc(ix.vf(1):ix.vf(2))=vf+dt/tf_*(v-vf);
xc(ix.uof(1):ix.uof(2))=uf+dt/tf_*(ueff-uf);
xc(ix.wf(1):ix.wf(2))=wf+dt/tf_*(w-wf);
xc(ix.uif(1):ix.uif(2))=tf+dt/tf_*(tauh-tf);
end
xc(ix.Omh(1):ix.Omh(2))=Omh+dt/P.tau_m0*(Wc-Omh);
alpha=P.J0\(tau-cross(w,P.J0*w));
aux=[ulim; uf-af; alpha; alpha-nuw; T; p-pd; eR; eR];
end

function e=qerr(qa,qb)
qe=quatmul([qa(1);-qa(2:4)],qb);
if qe(1)<0, qe=-qe; end
e=2*qe(2:4);
end

function [x1,x2]=lp2(x1,x2,u,wc,z,dt)
x2=x2+dt*(wc^2*(u-x1)-2*z*wc*x2); x1=x1+dt*x2;
end
