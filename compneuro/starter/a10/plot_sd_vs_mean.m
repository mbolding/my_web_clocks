function plot_sd_vs_mean(labels, means, sds, ses, fit)
% PLOT_SD_VS_MEAN  Spread against mean, one point per size, with
%   standard-error bars, and the fitted lines if fit holds them. Points or
%   lines that are NaN are skipped.
means = means(:);
sds = sds(:);
ses = ses(:);
ok = isfinite(means) & isfinite(sds);
hold on;
if any(ok)
    e = ses(ok);
    e(~isfinite(e)) = 0;
    errorbar(means(ok), sds(ok), e, 'ko');
    idx = find(ok);
    for i = 1:numel(idx)
        text(means(idx(i)), sds(idx(i)), ['  ' labels{idx(i)}], 'FontSize', 8, 'Interpreter', 'none');
    end
    xmax = max(1.1 * max(means(ok)), 0.1);
else
    text(0.5, 0.5, 'No points yet: write cycle_peaks and summarize', 'Units', 'normalized', ...
        'HorizontalAlignment', 'center', 'Color', [0.5 0.5 0.5], 'Interpreter', 'none');
    xmax = 10;
end
xs = linspace(0, xmax, 50);
if isfinite(fit.k)
    plot(xs, fit.k * xs, 'Color', [0.17 0.63 0.17], 'LineWidth', 2);
    text(0.03, 0.95, sprintf('through zero, k = %.3f', fit.k), 'Units', 'normalized', 'Color', [0.17 0.63 0.17]);
end
if isfinite(fit.slope)
    plot(xs, fit.intercept + fit.slope * xs, '--', 'Color', [1 0.5 0.05]);
    text(0.03, 0.88, sprintf('with intercept %.3f m/s^2', fit.intercept), 'Units', 'normalized', 'Color', [1 0.5 0.05]);
end
hold off;
xlim([0 xmax]);
yl = ylim;
ylim([0 max(yl(2), 0.1)]);
xlabel('Mean peak acceleration (m/s^2)');
ylabel('SD of peak acceleration (m/s^2)');
title('Does the spread grow in proportion to the mean?');
end
