function [t, p_star, q_star, dq_star] = min_jerk_plan(D, T, dt)
% MIN_JERK_PLAN  The minimum-jerk reach of signed distance D (m) over T (s).
%   Returns t, p_star, q_star and dq_star as row vectors sampled at
%   t = 0, dt, ..., T from the start of the movement. dt defaults to 1e-4 s.
if nargin < 3, dt = 1e-4; end
n = round(T / dt);
t = (0:n) * dt;
f = t / T;
p_star = D * (10 * f.^3 - 15 * f.^4 + 6 * f.^5);
q_star = D / T * (30 * f.^2 - 60 * f.^3 + 30 * f.^4);
dq_star = D / T^2 * (60 * f - 180 * f.^2 + 120 * f.^3);
end
