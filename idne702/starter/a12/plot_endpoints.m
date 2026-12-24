function plot_endpoints(err, outcome, w)
% PLOT_ENDPOINTS  Every reach's error along its direction (m; positive is
%   an overshoot) against the trial number on the current axes, colored by
%   outcome: 1 hit, 2 correct choice that missed, 3 wrong choice, 0 not
%   run. w is the target half-width (m), shaded.
n = 1:numel(err);
ax = gca();
shade_band(ax, 0, numel(err) + 1, -1000 * w, 1000 * w, [0.92 0.92 0.92]);
hold on;
plot([0 numel(err) + 1], [0 0], '-', 'Color', [0.5 0.5 0.5]);
names = {'hit', 'correct choice, missed', 'wrong choice'};
colors = {[0.17 0.63 0.17], [1 0.5 0.05], [0.84 0.15 0.16]};
h = [];
labels = {};
for code = 1:3
    sel = outcome == code & isfinite(err);
    if any(sel)
        h(end + 1) = plot(n(sel), 1000 * err(sel), 'o', 'MarkerSize', 3, ...
                          'MarkerFaceColor', colors{code}, 'Color', colors{code});
        labels{end + 1} = names{code};
    end
end
hold off;
xlim([0 numel(err) + 1]);
xlabel('trial');
ylabel('endpoint error (mm)');
if ~isempty(h), legend(h, labels, 'Location', 'southeast'); end
end
