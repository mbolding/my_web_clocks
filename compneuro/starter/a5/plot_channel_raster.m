function plot_channel_raster(y, spikes_ch, fs, t0, t1, fc)
% PLOT_CHANNEL_RASTER  One channel, in the current axes: its filtered wave on
% top, and one row of spikes per fiber below, from t0 to t1 seconds.
% spikes_ch is a cell array with one row vector of spike times (s) per fiber.
i0 = floor(t0 * fs) + 1; i1 = min(floor(t1 * fs), numel(y));
tt = 1000 * ((i0:i1) - 1) / fs;
yy = y(i0:i1);
m = max(abs(yy));
if m > 0
    yy = yy / m;
end
n = numel(spikes_ch);
cla; hold on;
plot(tt, n + 1.5 + 1.2 * yy, 'b-');
for k = 1:n
    s = spikes_ch{k};
    s = s(s >= t0 & s < t1);
    if ~isempty(s)
        xs = [1000 * s(:)'; 1000 * s(:)'; nan(1, numel(s))];
        ys = [(k - 0.4) * ones(1, numel(s)); (k + 0.4) * ones(1, numel(s)); nan(1, numel(s))];
        plot(xs(:), ys(:), 'k-');
    end
end
hold off;
xlim(1000 * [t0, t1]); ylim([0.3, n + 3]);
xlabel('Time (ms)'); ylabel('Fiber');
title(sprintf('Channel at %.0f Hz: filtered wave and spikes', fc));
end
