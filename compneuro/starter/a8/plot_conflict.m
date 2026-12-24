function plot_conflict(r)
% PLOT_CONFLICT  Mean response from the sound against the conflict, with the
% predicted line of slope w_pred, for one blur level r (one element of the
% results struct array), in the current axes.
hold on;
c = 5;
if ~isempty(r.levels)
    c = max(abs(r.levels)) + 1;
end
h1 = plot([-c c], [-c c], ':', 'Color', [0.5 0.5 0.5]);
h2 = plot([-c c], [0 0], '--', 'Color', [0.5 0.5 0.5]);
h3 = plot([-c c], [-c c] * r.w_pred, '-', 'Color', [0.17 0.63 0.17], 'LineWidth', 2);
h4 = [];
for k = 1:numel(r.levels)
    h4 = errbar_ci(r.levels(k), r.means(k), r.ci.means(k, :), [0 0 0], 'o');
end
hs = [h1 h2 h3];
labels = {'vision wins', 'hearing wins', sprintf('predicted, slope %.2f', r.w_pred)};
if ~isempty(h4)
    hs = [hs h4];
    labels{end + 1} = 'mean response';
end
legend(hs, labels, 'Location', 'northwest');
xlabel('Conflict, light minus sound (deg)');
ylabel('Mean response from the sound (deg)');
title(sprintf('Blur %g deg: measured slope %.2f', r.blur, r.slope));
end
