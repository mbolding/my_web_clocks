function shown = show_reaches(target, trials, n_targets)
% SHOW_REACHES  The first reach to each target among trials, in target order.
shown = zeros(1, n_targets);
for d = 0:n_targets - 1
    shown(d + 1) = trials(find(target(trials) == d, 1));
end
end
