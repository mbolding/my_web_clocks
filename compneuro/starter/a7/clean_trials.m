function keep = clean_trials(T, rt_min, rt_max)
% CLEAN_TRIALS  A logical mask of the trials to analyse: answered, and
%   rt_min <= rt <= rt_max (seconds). Prints how many were dropped.
rt = T.rt_ms / 1000;
none = strcmp(T.response, 'none');
fast = ~none & (rt < rt_min);
slow = ~none & (rt > rt_max);
keep = ~none & ~fast & ~slow;
fprintf('Dropped %d with no response, %d faster than %.0f ms and %d slower than %g s; kept %d of %d.\n', ...
    sum(none), sum(fast), rt_min * 1000, sum(slow), rt_max, sum(keep), numel(rt));
end
