function M = load_motion(path)
% LOAD_MOTION  Read the A10 motion-logging page's CSV into a struct.
%   M = load_motion(path)
%   One field per column: t_ms, block, size_label, tempo_bpm, ax, ay, az,
%   ax_g, ay_g, az_g. size_label is a cell array of labels such as
%   's2_10cm' (size 2, about 10 cm end to end); every other field is a
%   column of numbers, NaN where the phone gave no value.
expected = 't_ms,block,size_label,tempo_bpm,ax,ay,az,ax_g,ay_g,az_g';
fid = fopen(path, 'r');
if fid < 0
    error('load_motion: cannot open %s', path);
end
header = fgetl(fid);
header = strrep(strrep(header, char(13), ''), ' ', '');
if ~strcmp(header, expected)
    fclose(fid);
    error('load_motion: %s: expected the columns %s, found %s', path, expected, header);
end
C = textscan(fid, '%f %f %s %f %f %f %f %f %f %f', 'Delimiter', ',', 'EmptyValue', NaN);
fclose(fid);
n = min(cellfun(@numel, C));
M.t_ms = C{1}(1:n);
M.block = C{2}(1:n);
M.size_label = strtrim(C{3}(1:n));
M.tempo_bpm = C{4}(1:n);
M.ax = C{5}(1:n);
M.ay = C{6}(1:n);
M.az = C{7}(1:n);
M.ax_g = C{8}(1:n);
M.ay_g = C{9}(1:n);
M.az_g = C{10}(1:n);
end
