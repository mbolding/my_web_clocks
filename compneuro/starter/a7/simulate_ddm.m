function [rt, correct] = simulate_ddm(v, a, ter, n, s, dt, t_max)
% SIMULATE_DDM  n trials of dx = v dt + s dW from a/2, absorbing at a
%   (correct) and 0 (error), by Euler steps of dt.
%   [rt, correct] = simulate_ddm(v, a, ter, n, s, dt, t_max)
%   rt is the decision time plus ter, in s; correct is logical. A trial
%   still undecided at t_max gives rt NaN and correct false. Uses randn, so
%   call rng(seed) first for a repeatable run. The bound is checked at the
%   end of each step, so decision times run a little long (a few ms at
%   dt = 0.1 ms). Defaults: s = 0.1, dt = 1e-4, t_max = 5.
if nargin < 5 || isempty(s), s = 0.1; end
if nargin < 6 || isempty(dt), dt = 1e-4; end
if nargin < 7 || isempty(t_max), t_max = 5; end
x = repmat(a / 2, n, 1);
idx = (1:n)';                      % the trials still running
rt = NaN(n, 1);
correct = false(n, 1);
drift = v * dt;
noise = s * sqrt(dt);
for step = 1:round(t_max / dt)
    x = x + drift + noise * randn(numel(x), 1);
    up = x >= a;
    done = up | x <= 0;
    if any(done)
        rt(idx(done)) = step * dt + ter;
        correct(idx(up)) = true;
        x = x(~done);
        idx = idx(~done);
        if isempty(idx)
            break
        end
    end
end
end
