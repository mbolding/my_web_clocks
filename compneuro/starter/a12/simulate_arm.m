function [p, q] = simulate_arm(u, m, b, k, dt, piece)
% SIMULATE_ARM  The hand as a point mass on a line, m d2p/dt2 = F - b dp/dt,
%   starting at rest at 0, driven by the command u (one value per step)
%   through a noisy muscle, F = u (1 + k xi), with xi a standard normal
%   number drawn once per piece seconds and held. Semi-implicit Euler: the
%   velocity is updated first and the new velocity moves the position.
%   Defaults: m = 1.2 kg, b = 5 N s/m, k = 0.2, dt = 1e-4 s, piece = 0.01 s.
%   Returns p and q, position and velocity, one more sample than steps, so
%   p(end) is where the hand is at the end of u. It uses randn, so seed
%   with rng first if you want a run to repeat.
%   (For the stretch, the feedback term is added to u step by step, so the
%   line that makes F moves inside the loop.)
if nargin < 2, m = 1.2; end
if nargin < 3, b = 5.0; end
if nargin < 4, k = 0.2; end
if nargin < 5, dt = 1e-4; end
if nargin < 6, piece = 0.01; end
n = numel(u) - 1;                     % steps: the last sample of u ends the plan
per = max(1, round(piece / dt));
xi = randn(1, floor(n / per) + 1);
F = u(1:n) .* (1 + k * xi(floor((0:n - 1) / per) + 1));   % the force on each step
p = zeros(1, n + 1);
q = zeros(1, n + 1);
c = dt / m;
for i = 1:n
    q(i + 1) = q(i) + c * (F(i) - b * q(i));
    p(i + 1) = p(i) + dt * q(i + 1);
end
end
