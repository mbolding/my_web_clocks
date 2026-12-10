function plot_cochleagram(ax_overview, ax_zoom, Y, fs, fcs, t0, t1)
% PLOT_COCHLEAGRAM  Your voice as the filter bank sees it. Overview: each
% channel's level in 5 ms frames, in dB. Zoom: the half-wave rectified
% outputs from t0 to t1 seconds, where single cycles show.
n_ch = numel(fcs);
hop = round(0.005 * fs);
nfr = floor(size(Y, 2) / hop);
lev = zeros(n_ch, nfr);
for k = 1:n_ch
    lev(k, :) = sqrt(mean(reshape(Y(k, 1:nfr * hop), hop, nfr) .^ 2, 1));
end
db = 20 * log10(lev / max(lev(:)) + 1e-6);
ticks = 1:6:n_ch;
labels = cell(1, numel(ticks));
for i = 1:numel(ticks)
    labels{i} = sprintf('%.0f', fcs(ticks(i)));
end
axes(ax_overview);
imagesc([0, nfr * hop / fs], [1, n_ch], db, [-50, 0]);
set(gca, 'YDir', 'normal', 'YTick', ticks, 'YTickLabel', labels);
colormap(gca, hot);
xlabel('Time (s)'); ylabel('Center frequency (Hz)');
title('Cochleagram: channel level (dB)');
i0 = floor(t0 * fs) + 1; i1 = min(floor(t1 * fs), size(Y, 2));
z = max(Y(:, i0:i1), 0);
zmax = max(z(:));
if zmax == 0
    zmax = 1;
end
axes(ax_zoom);
imagesc(1000 * [t0, t1], [1, n_ch], z / zmax, [0, 1]);
set(gca, 'YDir', 'normal', 'YTick', ticks, 'YTickLabel', labels);
colormap(gca, flipud(gray));
xlabel('Time (ms)'); ylabel('Center frequency (Hz)');
title('Rectified output, zoomed in');
end
