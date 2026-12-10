function ok = check_boundary(name, S, P)
% CHECK_BOUNDARY  Check S against the interface for boundary NAME:
%   'parts->inputs', 'inputs->core', 'core->output' or 'output->core'.
%   Prints each problem and returns true if there are none. Add your own
%   checks for the contract you agree with your neighbors.
bad = {};
switch name
    case 'parts->inputs'
        need = {'p_fail', 'jitter_s'};
    case 'inputs->core'
        need = {'t', 'bin', 'est', 'var', 'counts', 'pool'};
    case 'core->output'
        need = {'choice', 't_dec', 'target_cm', 'reached', 't_x', 'x'};
    case 'output->core'
        need = {'correct', 'hit', 'error_cm'};
    otherwise
        error('check_boundary: unknown boundary %s', name);
end
missing = need(~isfield(S, need));
if ~isempty(missing)
    bad{end + 1} = ['missing ', strjoin(missing, ', ')];
elseif strcmp(name, 'parts->inputs')
    if ~(S.p_fail >= 0 && S.p_fail < 1)
        bad{end + 1} = 'p_fail should be from 0 up to (not including) 1';
    end
    if ~(S.jitter_s >= 0 && S.jitter_s < 0.05)
        bad{end + 1} = 'jitter_s should be in s, 0 to 0.05';
    end
elseif strcmp(name, 'inputs->core')
    nb = numel(S.t);
    if numel(S.est) ~= nb || numel(S.var) ~= nb
        bad{end + 1} = 'est and var need one value per bin';
    end
    if ndims(S.counts) ~= 2 || size(S.counts, 2) ~= nb
        bad{end + 1} = 'counts should be neurons x bins';
    end
    if ~all(isfinite(S.est)) || any(S.var < 0)
        bad{end + 1} = 'est must be finite and var not negative (a bin with no spikes needs an answer)';
    end
    if nb > 1 && any(abs(diff(S.t) - S.bin) > 1e-9)
        bad{end + 1} = 't should step by bin (s)';
    end
elseif strcmp(name, 'core->output')
    if ~(S.choice == 1 || S.choice == -1)
        bad{end + 1} = 'choice should be +1 or -1';
    end
    if ~(S.t_dec >= 0 && S.t_dec <= 10)
        bad{end + 1} = 't_dec should be in s from stimulus onset';
    end
    if abs(abs(S.target_cm) - P.TARGET) > 1e-9 || sign(S.target_cm) ~= S.choice
        bad{end + 1} = sprintf('target_cm should be choice x %g cm', P.TARGET);
    end
elseif strcmp(name, 'output->core')
    if ~any(S.hit == [0 1]) || ~any(S.correct == [0 1])
        bad{end + 1} = 'hit and correct should be 0 or 1';
    end
    if ~isfinite(S.error_cm) || abs(S.error_cm) > 50
        bad{end + 1} = 'error_cm should be in cm';
    end
end
for k = 1:numel(bad)
    fprintf('  %s: %s\n', name, bad{k});
end
ok = isempty(bad);
end
