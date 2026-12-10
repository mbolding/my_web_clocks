function save_boundaries(trial, filename)
% SAVE_BOUNDARIES  Save a trial from run_system as a .mat file (-v7, which
%   scipy.io.loadmat reads) of flat fields named <stage>_<field> (sens_est,
%   dec_t_dec, move_endpoint_cm, ...).
flat.stim_deg = trial.stim_deg;
stages = {'parts', 'sens', 'dec', 'plan', 'move', 'outcome', 'core'};
for s = 1:numel(stages)
    S = trial.(stages{s});
    f = fieldnames(S);
    for k = 1:numel(f)
        v = S.(f{k});
        if islogical(v)
            v = double(v);
        end
        flat.([stages{s}, '_', f{k}]) = v;
    end
end
save(filename, '-struct', 'flat', '-v7');
end
