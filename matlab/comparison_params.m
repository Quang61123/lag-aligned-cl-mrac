function Pc=comparison_params(P,C)
% Ki belongs only to the nominal controller design; plant_deriv does not read it.
% Independent geometric position/attitude proportional scales, with sqrt derivative scales.
Pc=P;
if C.type==4 && isfield(C,'geo_att_scale') && C.geo_att_scale~=C.geo_scale
 ratio=C.geo_att_scale/C.geo_scale;
 Pc.Ki=[ratio*P.Ki(1),sqrt(ratio)*P.Ki(2)];
end
end
