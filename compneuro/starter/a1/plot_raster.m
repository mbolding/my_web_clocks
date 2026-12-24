function plot_raster(spike_trains, t_max, title_text)
% PLOT_RASTER  One row per trial, a tick at every spike, in the current axes.
n = numel(spike_trains);
cla; hold on;
for k = 1:n
    s = spike_trains{k};
    if ~isempty(s)
        x = [s(:)'; s(:)'; nan(1, numel(s))];
        y = [(k - 0.4) * ones(1, numel(s)); (k + 0.4) * ones(1, numel(s)); nan(1, numel(s))];
        plot(x(:), y(:), 'k-');
    end
end
hold off;
xlim([0 t_max]); ylim([0.4, n + 0.6]);
set(gca, 'YTick', [1, 5:5:n]);
xlabel('Time (ms)'); ylabel('Trial');
title(title_text);
end
