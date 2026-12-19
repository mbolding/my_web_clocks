function [choice, t_dec, x] = decide(v, a, dt, s, t_max)
% DECIDE  PLACEHOLDER: replace with your A7 model.
%
%   A drift-diffusion decision: x starts at a/2 and takes steps
%   x = x + v dt + s sqrt(dt) xi until it reaches a (choose the right-hand
%   target) or 0 (the left). v is signed: +V when the right-hand target is
%   correct, -V when the left is. dt, s and t_max default to 1e-4 s, 0.1
%   and 5 s.
%   Returns choice, +1 (right) or -1 (left), t_dec, the decision time in s,
%   and x, the path, one value per time step from the start. If no bound is
%   reached by t_max, it chooses the side x is on. It uses randn, so seed
%   with rng first if you want a run to repeat.
if nargin < 3, dt = 1e-4; end
if nargin < 4, s = 0.1; end
if nargin < 5, t_max = 5; end
n_max = round(t_max / dt);
x = a / 2 + [0, cumsum(v * dt + s * sqrt(dt) * randn(1, n_max))];
i = find(x >= a | x <= 0, 1);
if isempty(i), i = n_max + 1; end
if x(i) >= a / 2, choice = 1; else, choice = -1; end
t_dec = (i - 1) * dt;
x = x(1:i);
end
