function y = measure(x, n)
%MEASURE  Sensor model: y = [p; v; q; w] corrupted by the noise sample n (12x1)
%   (position, velocity, attitude rotation vector, gyro).
dq = [1; n(7:9)/2]; dq = dq/norm(dq);
q = quatmul(x(7:10), dq);
y = [x(1:3) + n(1:3); x(4:6) + n(4:6); q/norm(q); x(11:13) + n(10:12)];
end
