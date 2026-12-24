function plot_release_average(spike_times, observed, expected, ttl)
% PLOT_RELEASE_AVERAGE  Release probability per spike: observed (the
%   average over trials, one value per spike) as dots, and expected (p x,
%   one value per spike) as a line on top. Pass [] for expected to leave it
%   out. Draws into the current axes.
if nargin < 3, expected = []; end
if nargin < 4, ttl = ''; end
t = spike_times(:)';
h = [];
names = {};
cla;
hold on
if numel(observed) == numel(t) && any(isfinite(observed))
    h(end + 1) = plot(t, observed(:)', '.', 'Color', [0.45 0.45 0.45], 'MarkerSize', 8);
    names{end + 1} = 'simulated, trial average';
end
if numel(expected) == numel(t) && any(isfinite(expected))
    h(end + 1) = plot(t, expected(:)', '-', 'Color', [0.85 0.4 0], 'LineWidth', 1.5);
    names{end + 1} = 'expected, p x';
end
hold off
ylim([0 1]);
if ~isempty(t), xlim([0 max(t(end), 1e-3)]); end
xlabel('time (s)');
ylabel('release per spike');
title(ttl);
if ~isempty(h), legend(h, names, 'Location', 'northeast'); end
end
