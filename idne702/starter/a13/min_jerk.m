function [p, q, dq] = min_jerk(D, T, t)
% MIN_JERK  Minimum-jerk path of signed distance D over T at times t (from
%   the start of the movement): position, velocity and acceleration, in D's
%   units per s and per s^2. Held at D after T.
f = min(max(t / T, 0), 1);
on = t <= T;
p = D * (10 * f.^3 - 15 * f.^4 + 6 * f.^5);
q = D / T * (30 * f.^2 - 60 * f.^3 + 30 * f.^4) .* on;
dq = D / T^2 * (60 * f - 180 * f.^2 + 120 * f.^3) .* on;
end
