function nz = noise_seq(P, S, seed, N)
%NOISE_SEQ  Reproducible white sensor-noise sequence (12 x N); zero if off.
if S.noise == 0, nz = zeros(12, N); return; end
rs = RandStream('mt19937ar', 'Seed', seed);
sig = [P.sig_p*ones(3,1); P.sig_v*ones(3,1); P.sig_a*ones(3,1); P.sig_w*ones(3,1)];
nz = sig.*randn(rs, 12, N);
end
