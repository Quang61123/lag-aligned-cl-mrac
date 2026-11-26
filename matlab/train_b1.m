function B1 = train_b1(P, Cteacher)
%TRAIN_B1  Reconstruction of the baseline B1 (after Madebo et al. 2024):
%   a 3-layer FFNN (10 tanh neurons) for position and an Elman RNN (10 tanh
%   neurons) for attitude, trained offline to imitate a conventional MRAC
%   (5000 / 4000 samples as published). Teacher flights (nominal, no noise):
%   helix S1, photography path S2 and set-point step S6 (ASSUMED - the
%   training trajectories of the baseline are not reported).
%   Result cached in b1_nets.mat.
if exist('b1_nets.mat', 'file')
    S = load('b1_nets.mat', 'B1'); B1 = S.B1;
    fprintf('B1 networks loaded from b1_nets.mat\n'); return
end
rng(1);
flights = {};
for s = [1 2 6]
    flights{end+1} = sim_run(P, Cteacher, scenario_def(s), 1); %#ok<AGROW>
end
%% position FFNN: per-axis samples [e_p, e_v, a_d] -> u
X = []; Y = [];
for f = 1:numel(flights)
    L = flights{f};
    ep = L.ref(:,1:3) - L.y(:,1:3); ev = L.ref(:,4:6) - L.y(:,4:6); ad = L.ref(:,7:9);
    for i = 1:3
        X = [X, [ep(:,i)'/P.nn_sc(1); ev(:,i)'/P.nn_sc(2); ad(:,i)'/P.nn_sc(3)]]; %#ok<AGROW>
        Y = [Y, L.aux(:,i)'/P.as];                                              %#ok<AGROW>
    end
end
idx = randperm(size(X,2), 5000);
neto = fitnet(10, 'trainlm');
neto.inputs{1}.processFcns = {}; neto.outputs{2}.processFcns = {};
neto.trainParam.showWindow = false; neto.trainParam.epochs = 300;
neto = train(neto, X(:,idx), Y(idx));
W1 = [neto.IW{1,1}, neto.b{1}]; W2 = [neto.LW{2,1}, neto.b{2}];
B1.tho = [W1(:); W2(:)];
B1.mse_ffnn = mean((W2*[tanh(W1*[X; ones(1,size(X,2))]); ones(1,size(X,2))] - Y).^2);
fprintf('B1 FFNN: normalised MSE = %.3e over all %d samples\n', B1.mse_ffnn, size(X,2));
%% attitude Elman RNN: 100 Hz windows, 4000 samples in total
seqX = {}; seqT = {};
nseq = 3*numel(flights); nkeep = floor(4000/nseq);
for f = 1:numel(flights)
    L = flights{f}; N = size(L.y,1);
    for i = 1:3
        k0 = randi([1, N - nkeep + 1]);                 % random window
        k = k0:k0+nkeep-1;
        xi = [-L.aux(k,19+i)'/P.nn_sc(4); -L.y(k,10+i)'/P.nn_sc(5)];
        ti = L.aux(k,6+i)'/P.als;
        seqX{end+1} = con2seq(xi); seqT{end+1} = con2seq(ti); %#ok<AGROW>
    end
end
Xs = catsamples(seqX{:}, 'pad'); Ts = catsamples(seqT{:}, 'pad');
neti = layrecnet(1, 10, 'trainlm');
neti.inputs{1}.processFcns = {}; neti.outputs{2}.processFcns = {};
neti.trainParam.showWindow = false; neti.trainParam.epochs = 200;
neti.divideFcn = 'dividetrain';
[Xp, Xi, Ai, Tp] = preparets(neti, Xs, Ts);
neti = train(neti, Xp, Tp, Xi, Ai);
W1i = [neti.IW{1,1}, neti.LW{1,1}, neti.b{1}]; W2i = [neti.LW{2,1}, neti.b{2}];
B1.thi = [W1i(:); W2i(:)];
Yp = neti(Xp, Xi, Ai);
B1.mse_rnn = mean((cell2mat(Yp) - cell2mat(Tp)).^2, 'all', 'omitnan');
B1.n_ffnn = 5000; B1.n_rnn = nkeep*nseq;
fprintf('B1 RNN: normalised MSE = %.3e (%d samples)\n', B1.mse_rnn, B1.n_rnn);
save('b1_nets.mat', 'B1');
end
