function C=agent_apply_cfg(C,kind,r)
%AGENT_APPLY_CFG  Map one grid row onto a configuration (same rules as tune_eval.m).
switch kind
 case 'mrac', C.go=r(1); C.gi=10*r(1); C.lo=r(2); C.li=5*r(2); C.kco=r(3); C.kci=r(3); C.lam=r(4);
 case 'geo',  C.geo_scale=r(1); C.geo_att_scale=r(2); C.tauf=r(3); C.kr=r(4); C.kri=r(4); C.geo_rate_tau=r(5);
 case 'indi', C.indi_po=r(1); C.indi_pi=r(2); C.tauf=r(3);
 case 'l1',   C.l1_as=r(1); C.l1_wo=r(2); C.l1_wi=r(3); C.l1_scale=r(4);
end
end
