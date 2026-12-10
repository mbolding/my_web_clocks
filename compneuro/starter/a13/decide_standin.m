function dec = decide_standin(sens, core, P, seed)
% DECIDE_STANDIN  STAND-IN for the core layer's decision (A7). x starts
%   at a/2 and steps x += KAPPA est dt + S sqrt(dt) xi until it reaches a
%   (right) or 0 (left), with est held through each bin. If no bound is
%   reached by the end of the stimulus, it chooses the side x is on.
%   Returns a struct with choice (+1 or -1), t_dec (s), target_cm, reached,
%   t_x and x. (core is the state that learn updates; this stand-in does
%   not use it.) Named decide_standin so that a decide.m brought from A12
%   cannot replace it by accident.
rng(seed);
dt = P.DT;  a = P.A_BOUND;
n = round(numel(sens.est) * sens.bin / dt);
v = P.KAPPA * hold_values(sens.est, sens.bin, dt, n);
noise = P.S * P.NOISE.decision * sqrt(dt) * randn(1, n);
x = a / 2 + [0, cumsum(v * dt + noise)];
out = find(x >= a | x <= 0, 1);
reached = ~isempty(out);
if reached
    i = out;
else
    i = n + 1;
end
if x(i) >= a / 2
    choice = 1;
else
    choice = -1;
end
dec.choice = choice;
dec.t_dec = (i - 1) * dt;
dec.target_cm = choice * P.TARGET;
dec.reached = reached;
dec.t_x = (0:i - 1) * dt;
dec.x = x(1:i);
end
