function plot_decisions(paths, a, dt)
% PLOT_DECISIONS  Decision paths x(t) on the current axes, paths a cell
%   array of rows from decide, with the bounds 0 and a.
if nargin < 3, dt = 1e-4; end
hold on;
for j = 1:numel(paths)
    x = paths{j};
    plot((0:numel(x) - 1) * dt, x, 'LineWidth', 0.8);
end
xl = xlim();
plot(xl, [a a], 'k-');
plot(xl, [0 0], 'k-');
plot(xl, [a a] / 2, ':', 'Color', [0.6 0.6 0.6]);
hold off;
xlabel('time from the stimulus (s)');
ylabel('decision variable x');
title('Decisions (placeholder model)');
end
