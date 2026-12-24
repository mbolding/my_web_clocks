function shade_band(ax, x0, x1, y0, y1, color)
% SHADE_BAND  A filled rectangle from (x0, y0) to (x1, y1) behind the lines,
%   for target windows and the latency.
patch(ax, [x0 x1 x1 x0], [y0 y0 y1 y1], color, 'EdgeColor', 'none');
end
