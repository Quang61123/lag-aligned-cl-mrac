function Ph = phi_inner(w, abl, P)
%PHI_INNER  Regressor of the rotational NN: bias, linear terms, gyroscopic
%   products and 8 Gaussian RBF neurons on the normalised body rate.
wn = w/P.ws;
d2 = sum((P.rbf_c - wn).^2, 1)';
Ph = [1; wn; abl/P.als; wn(2)*wn(3); wn(3)*wn(1); wn(1)*wn(2); ...
      exp(-d2/(2*P.rbf_w^2))];
end
