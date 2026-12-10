function T = load_trials(path, keep_practice)
% LOAD_TRIALS  Read the A8 task's CSV into a struct with one field per column.
%   T = load_trials(path, keep_practice)
%   The columns are block, condition, blur, visual_deg, audio_deg,
%   response_deg and rt_ms. condition is a cell array of 'V' (light alone),
%   'A' (sound alone) or 'VA' (both); blur is the standard deviation of the
%   light's Gaussian blob in degrees; the rest are numbers, NaN where there
%   was no light or no sound. The practice block (block 0) is dropped unless
%   keep_practice is true.
if nargin < 2
    keep_practice = false;
end
expected = 'block,condition,blur,visual_deg,audio_deg,response_deg,rt_ms';
fid = fopen(path, 'r');
if fid < 0
    error('load_trials: cannot open %s', path);
end
header = fgetl(fid);
header = strrep(strrep(header, char(13), ''), ' ', '');
if ~strcmp(header, expected)
    fclose(fid);
    error('load_trials: %s: expected the columns %s, found %s', path, expected, header);
end
C = textscan(fid, '%f %s %f %f %f %f %f', 'Delimiter', ',');
fclose(fid);
n = min(cellfun(@numel, C));
T.block = C{1}(1:n);
T.condition = strtrim(C{2}(1:n));
T.blur = C{3}(1:n);
T.visual_deg = C{4}(1:n);
T.audio_deg = C{5}(1:n);
T.response_deg = C{6}(1:n);
T.rt_ms = C{7}(1:n);
if ~keep_practice
    keep = T.block > 0;
    names = fieldnames(T);
    for k = 1:numel(names)
        T.(names{k}) = T.(names{k})(keep);
    end
end
end
