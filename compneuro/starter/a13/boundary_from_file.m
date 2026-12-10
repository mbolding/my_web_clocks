function S = boundary_from_file(flat, stage)
% BOUNDARY_FROM_FILE  Rebuild one stage's output ('parts', 'sens', 'dec',
%   'plan', 'move', 'outcome', 'core') from load_boundaries, as the struct
%   that stage returns. Vectors come back as rows.
S = struct();
f = fieldnames(flat);
pre = [stage, '_'];
for k = 1:numel(f)
    if strncmp(f{k}, pre, numel(pre))
        v = double(flat.(f{k}));
        if isvector(v)
            v = v(:)';
        end
        S.(f{k}(numel(pre) + 1:end)) = v;
    end
end
end
