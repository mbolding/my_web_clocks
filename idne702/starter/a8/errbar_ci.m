function h = errbar_ci(x, y, ci, col, mk)
% ERRBAR_CI  A point at (x, y) with a vertical bar from ci(1) to ci(2), no bar if NaN.
%   Returns the handle of the point, for a legend.
if all(isfinite(ci))
    w = 0.06;
    line([x x], ci, 'Color', col);
    line([x - w, x + w], [ci(1) ci(1)], 'Color', col);
    line([x - w, x + w], [ci(2) ci(2)], 'Color', col);
end
h = plot(x, y, mk, 'Color', col, 'MarkerFaceColor', col);
end
