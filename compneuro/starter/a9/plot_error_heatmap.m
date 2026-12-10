function plot_error_heatmap(delta_trials, title_text, P)
% PLOT_ERROR_HEATMAP  The error on every trial, in the current axes: trial
%   down, time from the cue across. The color is clipped at +-P.CLIP and
%   grows as the square root of the error (purple negative, orange positive).
shown = sign(delta_trials) .* sqrt(min(abs(delta_trials) / P.CLIP, 1));
tt = window_time(P);
n = size(delta_trials, 1);
imagesc(tt, 1:n, shown, [-1 1]);
v = linspace(0, 1, 32)';
neg = [0.25 0.10 0.45]; pos = [0.55 0.30 0.02]; mid = [0.97 0.97 0.96];
cmap = [mid + flipud(v) .* (neg - mid); mid + v .* (pos - mid)];
colormap(gca, cmap);
cb = colorbar;
ticks = [-1 -0.5 0 0.5 1];
tick_labels = {sprintf('%+.2f', -P.CLIP), sprintf('%+.2f', -P.CLIP / 4), '0', ...
               sprintf('%+.2f', P.CLIP / 4), sprintf('%+.2f', P.CLIP)};
if exist('OCTAVE_VERSION', 'builtin')
    set(cb, 'YTick', ticks, 'YTickLabel', tick_labels);   % Octave: the colorbar is an axes
else
    set(cb, 'Ticks', ticks, 'TickLabels', tick_labels);   % MATLAB R2014b and later
end
hold on;
plot([0 0], [0.5 n + 0.5], 'k:');
plot([P.D P.D] * P.DT, [0.5 n + 0.5], 'k:');
hold off;
xlabel('Time from the cue (s)'); ylabel('Trial');
title(title_text, 'Interpreter', 'none');   % so P_REWARD shows as written
end
