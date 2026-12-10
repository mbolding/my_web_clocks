function t = poisson_train(rate, duration)
% POISSON_TRAIN  Spike times (s) of a Poisson train at rate (Hz), from 0 up
%   to duration (s). The intervals are drawn from an exponential
%   distribution with mean 1 / rate, using rand, so seed with rng first if
%   you want a run to repeat. Returns a row vector.
n_guess = floor(rate * duration + 5 * sqrt(rate * duration + 1) + 10);
t = cumsum(-log(1 - rand(1, n_guess)) / rate);
while t(end) < duration
    more = t(end) + cumsum(-log(1 - rand(1, n_guess)) / rate);
    t = [t more];
end
t = t(t < duration);
end
