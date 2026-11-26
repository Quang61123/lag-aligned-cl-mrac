function agent_refine_round1()
%AGENT_REFINE_ROUND1  First refinement: INDI selected tau = 200 ms (upper edge);
%   L1 selected a_o = 10 and omega_ci = 10 (lower edges).
[a,b,c]=ndgrid([1 2 4],[0.25 0.5 1],[0.2 0.3 0.4 0.8]); agent_stage_refine('INDI',[a(:) b(:) c(:)]);
[a,b,c,d]=ndgrid([2.5 5 10],[2 5 10],[2 5 10],[0.5 1 2]); agent_stage_refine('L1',[a(:) b(:) c(:) d(:)]);
end
