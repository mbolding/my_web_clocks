function t = regular_train(rate, duration)
% REGULAR_TRAIN  Spike times (s) of a regular train at rate (Hz), from 0 up
%   to duration (s). Returns a row vector.
n = ceil(rate * duration - 1e-9);
t = (0:n - 1) / rate;
end
