function xc = ctrl_loop(xc, y, ref, P, C, N) %#codegen
%CTRL_LOOP  Calls ctrl_step N times (benchmark helper for timing_test.m,
%   avoids measuring MEX argument marshalling).
for k = 1:N
    [~, xc] = ctrl_step(xc, y, ref, P, C);
end
end
