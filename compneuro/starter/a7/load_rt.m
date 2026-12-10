function T = load_rt(path, keep_practice)
% LOAD_RT  Read the A7 task's CSV into a struct with one field per column.
%   T = load_rt(path, keep_practice)
%   The columns are block, instruction, level, stim_side, response, correct
%   and rt_ms. instruction, stim_side and response are cell arrays of char
%   ('neutral', 'speed' or 'accuracy'; 'left' or 'right'; 'left', 'right' or
%   'none'); the rest are numbers, rt_ms NaN when there was no response. The
%   practice block (block 0) is dropped unless keep_practice is true.
if nargin < 2
    keep_practice = false;
end
expected = 'block,instruction,level,stim_side,response,correct,rt_ms';
fid = fopen(path, 'r');
if fid < 0
    error('load_rt: cannot open %s', path);
end
header = fgetl(fid);
header = strrep(strrep(header, char(13), ''), ' ', '');
if ~strcmp(header, expected)
    fclose(fid);
    error('load_rt: %s: expected the columns %s, found %s', path, expected, header);
end
C = textscan(fid, '%f %s %f %s %s %f %f', 'Delimiter', ',');
fclose(fid);
n = min(cellfun(@numel, C));
T.block = C{1}(1:n);
T.instruction = strtrim(C{2}(1:n));
T.level = C{3}(1:n);
T.stim_side = strtrim(C{4}(1:n));
T.response = strtrim(C{5}(1:n));
T.correct = C{6}(1:n);
T.rt_ms = C{7}(1:n);
if ~keep_practice
    keep = T.block > 0;
    names = fieldnames(T);
    for k = 1:numel(names)
        T.(names{k}) = T.(names{k})(keep);
    end
end
end
