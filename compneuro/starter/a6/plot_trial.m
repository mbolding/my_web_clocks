function plot_trial(counts, prefs, theta_true, est, est_names, P)
% PLOT_TRIAL  One trial on the current axes: a bar per neuron at its
%   preferred direction, the mean count the tuning curves predict for the
%   true direction, a line at the true direction, and a dashed line at
%   each estimate.
%
%   counts      the trial's spike counts
%   prefs       preferred directions (radians)
%   theta_true  the true direction (radians)
%   est         a vector of estimates (radians; NaN ones are skipped), or []
%   est_names   a cell array of their names, such as {'population vector'}
if nargin < 4, est = []; end
if nargin < 5, est_names = {}; end
if nargin < 6, P = a6_params(); end
DEG = P.DEG;
prefs_deg = prefs(:)' * DEG;
width = 0.8;
h = bar(prefs_deg, counts(:)', width);
set(h, 'FaceColor', [0.6 0.6 0.6], 'EdgeColor', 'none');
hold on
grid_th = linspace(0, 2 * pi, 721);
% the mean count of a neuron whose preferred direction is at each grid point
mean_count = (P.R0 + P.RMAX * exp(P.KAPPA * (cos(theta_true - grid_th) - 1))) * P.T_COUNT;
plot(grid_th * DEG, mean_count, 'k-', 'LineWidth', 1);
names = {'spike count', 'mean count, f(theta) T', 'true direction'};
yl = [0, max([counts(:); mean_count(:)]) * 1.15 + 0.5];
plot(mod(theta_true, 2 * pi) * DEG * [1 1], yl, 'k-', 'LineWidth', 1.5);
colors = [0 0.45 0.74; 0.85 0.33 0.1; 0.47 0.67 0.19; 0.49 0.18 0.56];
for k = 1:numel(est)
    if isfinite(est(k))
        plot(est(k) * DEG * [1 1], yl, '--', 'Color', colors(mod(k - 1, 4) + 1, :), 'LineWidth', 1.5);
        names{end + 1} = est_names{k};
    end
end
hold off
xlim([0 360]);
ylim(yl);
set(gca, 'XTick', 0:90:360);
xlabel('preferred direction (degrees)');
ylabel('spike count');
legend(names, 'Location', 'northeast');
end
