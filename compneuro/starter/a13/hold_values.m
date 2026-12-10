function out = hold_values(values, step_in, step_out, n_out)
% HOLD_VALUES  Go to a finer time step by holding: values(j) covers
%   [(j-1) step_in, j step_in). Returns n_out values (a row) on the grid
%   0, step_out, 2 step_out, ...; past the last value the last is held.
j = floor((0:n_out - 1) * step_out / step_in + 1e-9) + 1;
values = values(:)';
out = values(min(j, numel(values)));
end
