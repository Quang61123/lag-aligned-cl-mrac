function [C,info]=agent_select(T,F,name,budget)
%AGENT_SELECT  Common selection rule: lowest design cost J (S2-S4, seed 1) among the
%   candidates whose S7 activity (seed 1) does not exceed the budget.
f=find(strcmp({F.name},name)); q=T(strcmp(T.Family,name),:);
ok=q.S7Completed & q.DW7<=budget & isfinite(q.J_mm);
assert(any(ok),'no admissible candidate for %s',name);
J=q.J_mm; J(~ok)=inf; [Jb,i]=min(J);
C=agent_apply_cfg(F(f).C,F(f).kind,F(f).cfg(q.Idx(i),:));
info=struct('Family',name,'Idx',q.Idx(i),'Cfg',q.Cfg{i},'J_mm',Jb,'DW7',q.DW7(i),'Admissible',sum(ok),'GridSize',height(q));
end
