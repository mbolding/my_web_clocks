function [tg, a, ax_vec, rate] = block_trace(M, block, use_gravity, fs, smooth_hz)
% BLOCK_TRACE  One recording as acceleration along the axis of motion.
%   [t, a, axis, rate] = block_trace(M, block, use_gravity, fs, smooth_hz)
%   t (s) and a (m/s^2) on an even grid at fs Hz, the axis of motion as a
%   unit vector in the phone's frame, and the phone's own rate (readings per
%   second). The readings are put on the grid by linear interpolation. With
%   use_gravity, or when the phone gave no values without g, the columns with
%   g are used and their slow part (below about 0.15 Hz) is subtracted. The
%   axis is the direction of largest variance, with its largest component
%   made positive, so the sign of a is arbitrary but repeatable.
k = M.block == block;
t = M.t_ms(k) / 1000;
if use_gravity
    X = [M.ax_g(k), M.ay_g(k), M.az_g(k)];
else
    X = [M.ax(k), M.ay(k), M.az(k)];
    if mean(all(isfinite(X), 2)) < 0.5
        X = [M.ax_g(k), M.ay_g(k), M.az_g(k)];
        use_gravity = true;
    end
end
ok = isfinite(t) & all(isfinite(X), 2);
t = t(ok);
X = X(ok, :);
[t, order] = sort(t);
X = X(order, :);
keep = [true; diff(t) > 0];                  % drop repeated time stamps
t = t(keep);
X = X(keep, :);
if numel(t) > 1
    rate = (numel(t) - 1) / (t(end) - t(1));
else
    rate = NaN;
end
tg = (ceil(t(1) * fs):floor(t(end) * fs))' / fs;
G = zeros(numel(tg), 3);
for j = 1:3
    G(:, j) = interp1(t, X(:, j), tg, 'linear');
end
if use_gravity
    for j = 1:3
        G(:, j) = G(:, j) - gauss_smooth(G(:, j), fs, 0.15);
    end
end
G = G - repmat(mean(G, 1), size(G, 1), 1);
[~, ~, V] = svd(G, 'econ');
ax_vec = V(:, 1)';
[~, im] = max(abs(ax_vec));
if ax_vec(im) < 0
    ax_vec = -ax_vec;
end
a = gauss_smooth(G * ax_vec', fs, smooth_hz);
end
