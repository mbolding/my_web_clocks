function plot_detectors(ax_img, ax_sum, counts, delays, fcs, itd_true, itd_est)
% PLOT_DETECTORS  The detector counts for one source: each channel's rise
% above its own minimum as an image, and the sum over channels, with the true
% ITD (dashed red) and the estimate (dotted green).
d_ms = 1000 * delays;
n_ch = numel(fcs);
rise = counts - repmat(min(counts, [], 2), 1, size(counts, 2));
ticks = 1:6:n_ch;
labels = cell(1, numel(ticks));
for i = 1:numel(ticks)
    labels{i} = sprintf('%.0f', fcs(ticks(i)));
end
axes(ax_img);
imagesc([d_ms(1), d_ms(end)], [1, n_ch], rise);
set(gca, 'YDir', 'normal', 'YTick', ticks, 'YTickLabel', labels);
ylabel('Center frequency (Hz)');
title('Detector counts by channel');
hold on;
plot(1000 * itd_true * [1 1], [0.5, n_ch + 0.5], 'r--');
if ~isnan(itd_est)
    plot(1000 * itd_est * [1 1], [0.5, n_ch + 0.5], 'g:');
end
hold off;
axes(ax_sum);
total = sum(counts, 1);
plot(d_ms, total, 'k-');
hold on;
yl = [min(total), max(total)];
if yl(2) <= yl(1)
    yl = yl(1) + [-1, 1];
end
plot(1000 * itd_true * [1 1], yl, 'r--');
if ~isnan(itd_est)
    plot(1000 * itd_est * [1 1], yl, 'g:');
end
hold off;
xlim([d_ms(1), d_ms(end)]); ylim(yl);
xlabel('Internal delay (ms)'); ylabel('Summed counts');
end
