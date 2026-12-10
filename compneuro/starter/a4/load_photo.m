function s = load_photo(path, P)
% LOAD_PHOTO  One photo as an N by N contrast image, or [] if it is too
% small. Gray = luminance-weighted mean of R, G and B; undo the gamma; shrink
% by averaging blocks of pixels; crop the central N by N square.
v = imread(path);
if isa(v, 'uint8')
    v = double(v) / 255;
elseif isa(v, 'uint16')
    v = double(v) / 65535;
else
    v = double(v);
end
if size(v, 3) >= 3
    v = 0.2126 * v(:, :, 1) + 0.7152 * v(:, :, 2) + 0.0722 * v(:, :, 3);
end
L = v .^ P.GAMMA + 1e-4;               % luminance, kept above 0
b = max(1, floor(min(size(L)) / P.N)); % block size for shrinking
h = floor(size(L, 1) / b) * b;
w = floor(size(L, 2) / b) * b;
L = L(1:h, 1:w);
L = reshape(mean(reshape(L, b, h / b, b, w / b), 1), h / b, b, w / b);
L = reshape(mean(L, 2), h / b, w / b);
if min(size(L)) < P.N
    [~, name, ext] = fileparts(path);
    fprintf('  skipped %s%s: smaller than %d pixels\n', name, ext, P.N);
    s = [];
    return;
end
r0 = floor((size(L, 1) - P.N) / 2);
c0 = floor((size(L, 2) - P.N) / 2);
L = L(r0 + (1:P.N), c0 + (1:P.N));
s = (L - mean(L(:))) / mean(L(:));     % contrast
end
