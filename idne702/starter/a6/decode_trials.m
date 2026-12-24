function err = decode_trials(n, n_trials, sigma_delta, P)
% DECODE_TRIALS  Wrapped decoding errors (radians), one per trial, at
%   population size n.
%
% TODO: write this. For each of n_trials trials:
%   - draw a fresh true direction uniformly from 0 to 2 pi;
%   - draw one shift delta from a normal distribution with standard
%     deviation sigma_delta (radians; 0 means no input noise) and let the
%     whole population encode theta + delta (draw_counts);
%   - decode with population_vector. It returns NaN on trials it cannot
%     answer (with 1 neuron about 3 trials in 10 have no spikes): decide
%     what to do, for example guess at random, and count these trials;
%   - keep the error wrap_angle(estimate - theta), measured from the TRUE
%     direction, not from theta + delta.
% Return the n_trials errors; print the count, or return it as a second
% output. Until it is written it returns NaN, so the
% curves in a6_starter stay empty.
if nargin < 4, P = a6_params(); end
err = NaN(1, n_trials);   % placeholder
end
