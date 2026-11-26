function cfg = tune_grid(Cc)
%TUNE_GRID  Tuning grid of one adaptive controller: rows [gamma_o, l_o, kc, lambda].
G = [5 10 20 40 80 160 320 640 1280 2560 5120];   % upper value extends the grid edge
ls = Cc.lo; if Cc.lo > 0, ls = [0 5]; end      % l = 0: open-loop RM
kcs = 0; lams = Cc.lam; if Cc.kco > 0, kcs = [0.25 0.5 1]; lams = [0.5 2]; end
[g1,l1,k1,m1] = ndgrid(G, ls, kcs, lams); cfg = [g1(:) l1(:) k1(:) m1(:)];
end
