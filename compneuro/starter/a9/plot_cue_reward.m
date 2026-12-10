function plot_cue_reward(cue_err, rew_err, rewarded)
% PLOT_CUE_REWARD  Error at the cue and at the reward time against trial
%   number, in the current axes, the reward time split into rewarded and
%   unrewarded trials.
trial = 1:numel(cue_err);
plot(trial(rewarded), rew_err(rewarded), 'o', 'MarkerSize', 3, 'Color', [0.95 0.55 0.1]);
hold on;
plot(trial(~rewarded), rew_err(~rewarded), 'x', 'MarkerSize', 4, 'Color', [0.8 0.1 0.1]);
plot(trial, cue_err, '-', 'Color', [0.1 0.6 0.2], 'LineWidth', 1.5);
plot(trial([1 end]), [0 0], '-', 'Color', [0.6 0.6 0.6]);
hold off;
xlabel('Trial'); ylabel('TD error');
loc = 'best';
if exist('OCTAVE_VERSION', 'builtin')
    loc = 'northeast';   % Octave has no 'best' and would warn, then use this
end
legend({'reward time, rewarded', 'reward time, no reward', 'cue'}, 'Location', loc);
end
