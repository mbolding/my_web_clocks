function plot_train_response(spike_times, released, full, window, ttl)
% PLOT_TRAIN_RESPONSE  One synapse on one train, three rows: every
%   presynaptic spike, the spikes that found the site full, and the spikes
%   that released. window is [t0 t1] in s ([] shows everything). The axis
%   gets a small margin, so spikes at the ends of the window (such as one at
%   t = 0) stay visible. Draws into the current axes.
t = spike_times(:)';
released = logical(released(:)');
full = logical(full(:)');
if nargin < 4 || isempty(window)
    if isempty(t), window = [0 1]; else window = [0 t(end)]; end
end
if nargin < 5, ttl = ''; end
sel = (t >= window(1)) & (t <= window(2));
rows = {2, true(size(t)), [0.55 0.55 0.55]; ...
        1, full, [0.12 0.47 0.71]; ...
        0, released, [0 0 0]};
cla;
hold on
for r = 1:3
    y = rows{r, 1};
    mask = rows{r, 2};
    if numel(mask) ~= numel(t), mask = false(size(t)); end
    tt = t(sel & mask);
    if ~isempty(tt)
        plot([tt; tt], [y - 0.35; y + 0.35] * ones(1, numel(tt)), '-', 'Color', rows{r, 3}, 'LineWidth', 1.2);
    end
end
hold off
set(gca, 'YTick', [0 1 2], 'YTickLabel', {'released', 'site full', 'spike'});
ylim([-0.6 2.6]);
pad = 0.02 * (window(2) - window(1));
xlim([window(1) - pad, window(2) + pad]);
xlabel('time (s)');
title(ttl);
end
