function [p,v,a,psi] = traj_ref(t, id)
%TRAJ_REF  Reference trajectories (identical for all controllers).
%   id = 1 : baseline helix (Madebo et al. 2024) xd = cos t, yd = sin t, zd = t, psi = -0.5
%   id = 2 : aerial-photography lawn-mower path at 9 m altitude, 2 m/s
%            (take-off 0 -> 9 m in 6 s, legs of 10 m, U-turns of radius 1.5 m;
%             geometry ASSUMED, altitude/speed from the baseline)
%   id = 3 : hover set-point (1, 1, 2) m, psi = 0 (step test)
%   id = 4 : figure-eight (lemniscate) at 5 m, A = 4 m, 0.4 rad/s after a
%            3 s phase ramp, yaw psi = 0.3 sin(0.2 t)   (validation)
%   id = 5 : fast helix, radius 2 m, 0.6 rad/s, climb 0.5 m/s, psi = 0.3 (validation)
p = zeros(3,1); v = zeros(3,1); a = zeros(3,1); psi = 0;
switch id
    case 1
        p = [cos(t); sin(t); t];
        v = [-sin(t); cos(t); 1];
        a = [-cos(t); -sin(t); 0];
        psi = -0.5;
    case 2
        T0 = 6; H = 9;
        if t < T0
            x = t/T0;
            p(3) = H*(10*x^3 - 15*x^4 + 6*x^5);
            v(3) = H*(30*x^2 - 60*x^3 + 30*x^4)/T0;
            a(3) = H*(60*x - 180*x^2 + 120*x^3)/T0^2;
        else
            V = 2; Tr = 2; tp = t - T0;
            if tp < Tr
                x = tp/Tr;
                s = V*Tr*(x^3 - x^4/2);
                sd = V*(3*x^2 - 2*x^3);
                sdd = V*(6*x - 6*x^2)/Tr;
            else
                s = V*Tr*0.5 + V*(tp - Tr); sd = V; sdd = 0;
            end
            [pp, dp, ddp] = mower_path(s);
            p = pp + [0;0;H];
            v = dp*sd;
            a = ddp*sd^2 + dp*sdd;
        end
        psi = 0;
    case 3
        p = [1;1;2]; psi = 0;
    case 4
        A = 4; w = 0.4; Tr = 3; H = 5;
        if t < Tr, th = w*t^2/(2*Tr); thd = w*t/Tr; thdd = w/Tr;
        else, th = w*(t - Tr/2); thd = w; thdd = 0; end
        s1 = sin(th); c1 = cos(th);
        dp  = [A*c1; A*cos(2*th); 0];
        ddp = [-A*s1; -2*A*sin(2*th); 0];
        p = [A*s1; A*s1*c1; H];
        v = dp*thd; a = ddp*thd^2 + dp*thdd;
        psi = 0.3*sin(0.2*t);
    case 5
        R = 2; w = 0.6;
        p = [R*cos(w*t); R*sin(w*t); 0.5*t];
        v = [-R*w*sin(w*t); R*w*cos(w*t); 0.5];
        a = [-R*w^2*cos(w*t); -R*w^2*sin(w*t); 0];
        psi = 0.3;
end
end

function [p, dp, ddp] = mower_path(s)
% Arc-length parametrised lawn-mower path in the horizontal plane.
L = 10; R = 1.5; Lc = pi*R; Lp = L + Lc;      % one leg + one U-turn
k = floor(s/Lp); r = s - k*Lp;                % leg index, position on leg
dirx = 1 - 2*mod(k,2);                        % +x on even legs, -x on odd
x0 = (1-dirx)/2*L; y0 = 2*R*k;                % start of the leg
p = zeros(3,1); dp = zeros(3,1); ddp = zeros(3,1);
if r < L
    p(1) = x0 + dirx*r; p(2) = y0;
    dp(1) = dirx;
else
    th = (r - L)/R;                           % turning angle 0..pi
    cx = x0 + dirx*L; cy = y0 + R;            % turn centre
    p(1) = cx + dirx*R*sin(th);
    p(2) = cy - R*cos(th);
    dp(1) = dirx*cos(th); dp(2) = sin(th);
    ddp(1) = -dirx*sin(th)/R; ddp(2) = cos(th)/R;
end
end
