function plot_trial_errors(delta_trials, rows, labels, P)
% PLOT_TRIAL_ERRORS  Error against time from the cue for the trials in rows
%   (1-based), one line each, in the current axes. Pass a mean over trials
%   as one row and rows = 1 to plot an average. labels is a cell array.
tt = window_time(P);
hold on;
for j = 1:numel(rows)
    plot(tt, delta_trials(rows(j), :), '.-');
end
plot(tt([1 end]), [0 0], '-', 'Color', [0.6 0.6 0.6]);
yl = ylim;
plot([0 0], yl, 'k:');
plot([P.D P.D] * P.DT, yl, 'k:');
hold off;
xlabel('Time from the cue (s)'); ylabel('TD error');
loc = 'best';
if exist('OCTAVE_VERSION', 'builtin')
    loc = 'northeast';   % Octave has no 'best' and would warn, then use this
end
if ~isempty(labels)
    legend(labels, 'Location', loc);
end
end
