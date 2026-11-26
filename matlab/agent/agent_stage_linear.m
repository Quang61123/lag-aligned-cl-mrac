function agent_stage_linear()
%AGENT_STAGE_LINEAR  T11: numerical local check of the sampled cascade at hover.
%   Equilibrium: noise-free hover at (1,1,2) m started at the set point and run for
%   60 s at controller period Ts (plant RK4 at 1 ms, zero-order hold).  The discrete
%   one-period map z+ = Phi(z), z = [plant state; controller states in use], is
%   linearized by central differences.  Two cases per controller and Ts:
%     frozen: W, Q, R held at their equilibrium values (states removed);
%     adaptive: the full map including W, Q, R.
%   With a constant hover regressor the weight directions orthogonal to the
%   regressor are not observable in the control and give eigenvalues at 1; they are
%   counted separately.  This is a numerical check, not a stability proof.
diary('agent_stage_linear.log'); cl=onCleanup(@()diary('off'));
s=load('guard_selected_controllers.mat','selected','P'); P=s.P; e=load('extended_controllers.mat','CC');
cs=[e.CC(1) s.selected([1 3 4])]; Ts=[1e-3 2e-3 4e-3];
jobs=[kron(1:numel(cs),ones(1,3)); repmat(1:3,1,numel(cs))]'; out=cell(size(jobs,1),1);
parfor n=1:size(jobs,1)
 out{n}=lin_one(P,cs(jobs(n,1)),Ts(jobs(n,2)));
end
rows={};
for n=1:size(jobs,1)
 r=out{n}; rows(end+1,:)={cs(jobs(n,1)).name,1000*Ts(jobs(n,2)),r.res,r.rho_frozen,r.n_frozen,r.rho_adapt,r.n_unit,r.n_adapt,r.rho_adapt_all,r.rho_s4w,r.res_s4w,r.wnorm_s4}; %#ok<AGROW>
end
X=cell2table(rows,'VariableNames',{'Controller','Ts_ms','EqResidual','RhoFrozen','NFrozen','RhoAdaptExclUnit','NUnit','NAdapt','RhoAdaptAll','RhoFrozenS4W','EqResidualS4W','WnormS4'});
disp(X); writetable(X,'agent_linear.csv'); save('agent_linear.mat','X','out');
end

function r=lin_one(P,C,Ts)
mc=round(Ts/P.dt); Pc=P; Pc.dt=Ts; ix=P.ix;
S=scenario_def(7); S.noise=0; S.p0=[1;1;2]; S.T=60;
x=init_state(P,S); xc=ctrl_init(Pc,C,S);
z0=[x;xc]; for k=1:round(S.T/Ts), z0=step_map(z0,P,Pc,C,S,mc); end
% indices of controller states that matter (B1 states and counter excluded)
use={'zm','qm','wm','vf','uof','Phof','wf','uif','Phif','Omh'}; ad={'Wo','Wi','Qo','Ro','Qi','Ri'};
if C.type==1, use={'zm','qm','wm','Omh'}; end   % LQR does not update the learning filters
ic=[]; for k=1:numel(use), ic=[ic ix.(use{k})(1):ix.(use{k})(2)]; end %#ok<AGROW>
ia=[]; for k=1:numel(ad), ia=[ia ix.(ad{k})(1):ix.(ad{k})(2)]; end %#ok<AGROW>
nx=17; r.res=norm(step_map(z0,P,Pc,C,S,mc)-z0,inf);
Jf=jac(z0,[1:nx nx+ic],P,Pc,C,S,mc); ev=eig(Jf); r.rho_frozen=max(abs(ev)); r.n_frozen=numel(ev);
if C.type==2
 Ja=jac(z0,[1:nx nx+ic nx+ia],P,Pc,C,S,mc); ev=eig(Ja); unit=abs(abs(ev)-1)<1e-6;
 r.n_unit=sum(unit); r.rho_adapt=max(abs(ev(~unit))); r.n_adapt=numel(ev); r.rho_adapt_all=max(abs(ev));
else
 r.n_unit=0; r.rho_adapt=r.rho_frozen; r.n_adapt=r.n_frozen; r.rho_adapt_all=r.rho_frozen;
end
% frozen weights taken from the end of the S4 run (seed 1, 1 ms), then hover equilibrium
r.rho_s4w=NaN; r.res_s4w=NaN; r.wnorm_s4=NaN;
if C.type==2
 o=sim_run(P,C,scenario_def(4),1); xf=o.xc_final; Cf=C; Cf.go=0; Cf.gi=0;
 x=init_state(P,S); xc=ctrl_init(Pc,Cf,S);
 xc(ix.Wo(1):ix.Wo(2))=xf(ix.Wo(1):ix.Wo(2)); xc(ix.Wi(1):ix.Wi(2))=xf(ix.Wi(1):ix.Wi(2));
 r.wnorm_s4=norm([xf(ix.Wo(1):ix.Wo(2)); xf(ix.Wi(1):ix.Wi(2))]);
 z=[x;xc]; for k=1:round(S.T/Ts), z=step_map(z,P,Pc,Cf,S,mc); end
 r.res_s4w=norm(step_map(z,P,Pc,Cf,S,mc)-z,inf);
 Jw=jac(z,[1:nx nx+ic],P,Pc,Cf,S,mc); r.rho_s4w=max(abs(eig(Jw)));
end
end

function z=step_map(z,P,Pc,C,S,mc)
x=z(1:17); xc=z(18:end); [pd,vd,ad,psid]=traj_ref(0,S.traj);
y=[x(1:6); x(7:10)/norm(x(7:10)); x(11:13)];
[Wc,xc]=ctrl_step(xc,y,[pd;vd;ad;psid],Pc,C);
for i=1:mc
 f=@(xx) plant_deriv(xx,Wc,0,P,S.sc); k1=f(x); k2=f(x+P.dt/2*k1); k3=f(x+P.dt/2*k2); k4=f(x+P.dt*k3);
 x=x+P.dt/6*(k1+2*k2+2*k3+k4); x(7:10)=x(7:10)/norm(x(7:10));
end
z=[x;xc];
end

function J=jac(z0,id,P,Pc,C,S,mc)
n=numel(id); J=zeros(n);
for k=1:n
 h=1e-6*max(1,abs(z0(id(k)))); zp=z0; zm=z0; zp(id(k))=zp(id(k))+h; zm(id(k))=zm(id(k))-h;
 fp=step_map(zp,P,Pc,C,S,mc); fm=step_map(zm,P,Pc,C,S,mc); J(:,k)=(fp(id)-fm(id))/(2*h);
end
end
