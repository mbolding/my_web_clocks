function [delta, w] = run_td(X, r, alpha, gamma)
% RUN_TD  TD(0) with a linear value V_t = X(t, :) * w, learned online over
%   the whole session. Returns delta, the TD error on every step (1 x
%   n_steps), and w, the final weights (w(k + 1) is the value k steps after
%   the cue).
[n_steps, k_features] = size(X);
w = zeros(k_features, 1);
delta = zeros(1, n_steps);
x_prev = zeros(1, k_features);   % features on the step before (none before the first step)
for t = 1:n_steps
    x = X(t, :);
    % TODO 1: the TD rule, from the equations on the background page.
    %   - the value now, V_t, and a step ago, V_(t-1), from the features and w
    %     (x and x_prev are rows, w is a column)
    %   - the TD error, stored in delta(t)
    %   - the weight update, applied to the features that were on at step t - 1
    % Until you do, every error stays 0.
    x_prev = x;
end
end
