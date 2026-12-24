function I = make_frozen_input(mu, sigma, tau_s, n_steps, dt, seed)
% MAKE_FROZEN_INPUT  mu plus sigma times an Ornstein-Uhlenbeck process with
% unit variance and correlation time tau_s (ms), as a row vector. The seed
% fixes it, so calling this once and reusing the result gives the same input
% on every trial. It reseeds the random number generator, so call it before
% you seed the intrinsic noise.
rng(seed);
a = exp(-dt / tau_s);
b = sqrt(1 - a * a);
z = randn(1, n_steps + 1);
x = zeros(1, n_steps);
v = z(1);
for i = 1:n_steps
    v = a * v + b * z(i + 1);
    x(i) = v;
end
I = mu + sigma * x;
end
