function [ix, n] = ctrl_index(P)
%CTRL_INDEX  Layout of the (fixed-size) controller state vector xc.
%   The same vector is used by every controller so that MATLAB and Simulink
%   share one implementation (ctrl_step.m).  ix.<name> = [first last].
no = P.no; ni = P.ni;
names = {'zm',6; 'qm',4; 'wm',3; ...                 % reference models
         'vf',3; 'uof',3; 'Phof',no; ...             % outer filters
         'wf',3; 'uif',3; 'Phif',ni; ...             % inner filters
         'Wo',no*3; 'Wi',ni*3; ...                   % NN output weights
         'Qo',no*no; 'Ro',no*3; 'Qi',ni*ni; 'Ri',ni*3; ...  % composite memory
         'B1o',10*4+11; 'B1i',10*13+11; 'B1h',30; 'B1u',3; 'cnt',1; ...
         'Omh',4};                                    % motor-model state  % baseline B1
n = 0; ix = struct();
for k = 1:size(names,1)
    ix.(names{k,1}) = [n+1, n+names{k,2}];
    n = n + names{k,2};
end
end
