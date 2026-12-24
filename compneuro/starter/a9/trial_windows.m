function E = trial_windows(delta, cue_steps, P)
% TRIAL_WINDOWS  One row per trial: the errors from P.PRE steps before the
%   cue to P.K - 1 steps after it. Column P.CUE_COL is the cue, P.REW_COL
%   the reward time.
idx = cue_steps(:) + (-P.PRE:P.K - 1);
E = reshape(delta(idx), size(idx));
end
