function plot_block(r, show_s)
% PLOT_BLOCK  The first show_s seconds of a recording after the dropped
%   cycles, with each kept cycle shaded in turn, and any peaks your
%   cycle_peaks found (drawn on the side of zero the trace is on).
t = r.t;
a = r.a;
if isempty(r.starts)
    t0 = t(1);
else
    t0 = t(r.starts(1));
end
w = t >= t0 & t <= t0 + show_s;
ymax = max(abs(a(w))) * 1.1;
if ~(ymax > 0)
    ymax = 1;
end
hold on;
for j = 1:2:numel(r.starts)
    x0 = t(r.starts(j)) - t0;
    if x0 > show_s
        break;
    end
    x1 = min(t(r.ends(j)), t0 + show_s) - t0;
    patch([x0 x1 x1 x0], [-ymax -ymax ymax ymax], [0.85 0.85 0.85], 'EdgeColor', 'none');
end
plot(t(w) - t0, a(w), 'Color', [0.12 0.47 0.71], 'LineWidth', 1);
plot([0 show_s], [0 0], 'Color', [0.5 0.5 0.5]);
pk = r.peaks_t;
if ~isempty(pk)
    s = pk >= t0 & pk <= t0 + show_s;
    v = abs(r.peaks_v(s)) .* sign(interp1(t, a, pk(s), 'linear', 0));
    plot(pk(s) - t0, v, 'k.', 'MarkerSize', 12);
end
hold off;
xlim([0 show_s]);
ylim([-ymax ymax]);
title(sprintf('Block %d: %s, %d cycles', r.block, r.label, numel(r.starts)), 'Interpreter', 'none');
xlabel('Time from the first kept cycle (s)');
ylabel('Acceleration (m/s^2)');
end
