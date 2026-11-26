function r = quatmul(a, b)
%QUATMUL  Hamilton product a (x) b, scalar-first quaternions.
r = [a(1)*b(1) - a(2:4)'*b(2:4);
     a(1)*b(2:4) + b(1)*a(2:4) + cross(a(2:4), b(2:4))];
end
