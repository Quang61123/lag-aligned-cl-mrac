function Ph = phi_outer(v, ubl, P)
%PHI_OUTER  Regressor of the translational NN: bias, linear terms and 8
%   Gaussian RBF neurons on the normalised velocity.
vn = v/P.vs;
d2 = sum((P.rbf_c - vn).^2, 1)';
Ph = [1; vn; ubl/P.as; exp(-d2/(2*P.rbf_w^2))];
end
