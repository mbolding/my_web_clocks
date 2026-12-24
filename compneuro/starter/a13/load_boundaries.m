function flat = load_boundaries(filename)
% LOAD_BOUNDARIES  Read a file written by save_boundaries (in MATLAB or
%   Python), as a struct of flat fields.
flat = load(filename);
end
