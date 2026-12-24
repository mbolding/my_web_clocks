function plot_reaches(t, paths, target, w, ttl)
% PLOT_REACHES  Hand paths p(t) in cm on the current axes against time from
%   the start of the movement, paths a cell array of rows, with the target
%   window (target +- w, in m) shaded.
if nargin < 5, ttl = ''; end
ax = gca();
shade_band(ax, t(1), t(end), 100 * (target - w), 100 * (target + w), [0.85 0.95 0.85]);
hold on;
for j = 1:numel(paths)
    plot(t, 100 * paths{j}, 'LineWidth', 0.8);
end
hold off;
xlabel('time from movement start (s)');
ylabel('hand position (cm)');
title(ttl);
end
