function plot_traces(t, V, V_det, window, n_show, ttl)
% PLOT_TRACES  Up to n_show trials of V (trials by time) in gray, with the
%   deterministic trace V_det on top (pass [] to leave it out), between the
%   times in window (ms). Draws into the current axes.
if nargin < 4 || isempty(window), window = [40 80]; end
if nargin < 5 || isempty(n_show), n_show = 5; end
if nargin < 6, ttl = ''; end
P = hh_params();
sel = t >= window(1) & t <= window(2);
hold on
for k = 1:min(n_show, size(V, 1))
    plot(t(sel), V(k, sel), 'Color', [0.6 0.6 0.6], 'LineWidth', 0.8);
end
% The step onset, kept out of the legend.
plot([P.T_HOLD P.T_HOLD], [-80 50], ':', 'Color', [0.8 0.8 0.8], ...
    'HandleVisibility', 'off');
if ~isempty(V_det)
    hd = plot(t(sel), V_det(sel), 'Color', [0.12 0.47 0.71], 'LineWidth', 1.5);
    % Made last, so MATLAB's legend does not add the lines drawn after it.
    legend(hd, 'deterministic', 'Location', 'northeast');
end
hold off
xlim(window);
xlabel('time (ms)');
ylabel('V (mV)');
title(ttl);
end
