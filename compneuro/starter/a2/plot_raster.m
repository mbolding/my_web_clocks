function plot_raster(spike_lists, t_on, t_end, ttl)
% PLOT_RASTER  One row per trial, a tick per spike. spike_lists is a cell
%   array of spike-time vectors. Draws into the current axes.
P = hh_params();
if nargin < 2 || isempty(t_on), t_on = P.T_HOLD; end
if nargin < 3 || isempty(t_end), t_end = P.T_END; end
if nargin < 4, ttl = ''; end
nt = max(numel(spike_lists), 1);
fill([0 t_on t_on 0], [0.3 0.3 nt + 0.7 nt + 0.7], [0.92 0.92 0.92], 'EdgeColor', 'none');
hold on
for k = 1:numel(spike_lists)
    s = spike_lists{k};
    for j = 1:numel(s)
        plot([s(j) s(j)], [k - 0.35 k + 0.35], 'k-');
    end
end
hold off
xlim([0 t_end]);
ylim([0.3 nt + 0.7]);
xlabel('time (ms)');
ylabel('trial');
title(ttl);
end
