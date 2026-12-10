function plot_timeline(trial, P)
% PLOT_TIMELINE  One trial with every stage on a shared time axis (s from
%   stimulus onset), in the current figure: the sensory spike counts, the
%   decoded estimate with +-1 SD, the decision variable to its bound, and
%   the hand with its plan. Dotted lines mark the decision and the start of
%   the movement.
s = trial.sens;  d = trial.dec;  pl = trial.plan;  mv = trial.move;
t_end = max(pl.t_start + P.T_MOVE + 0.1, d.t_dec + 0.3);
[~, order] = sort(-s.pool);
nb = numel(s.t);
ax = cell(1, 4);   % a cell, not zeros, so MATLAB keeps the Axes objects

ax{1} = subplot(4, 1, 1);
imagesc([0, nb * s.bin] + s.bin * [0.5, -0.5], [1, numel(order)], s.counts(order, :));
colormap(ax{1}, flipud(gray));
hold on;
plot([0, nb * s.bin], sum(s.pool > 0) + 0.5 * [1, 1], 'b-');
ylabel('neuron (right pool on top)');
title(sprintf('Sensors: spike counts per %d ms bin', round(1000 * s.bin)));

ax{2} = subplot(4, 1, 2);
edges = [s.t, s.t(end) + s.bin];
sd = sqrt(s.var);
[xx, hi] = stairs(edges, [s.est + sd, s.est(end) + sd(end)]);
[~, lo] = stairs(edges, [s.est - sd, s.est(end) - sd(end)]);
fill([xx(:); flipud(xx(:))], [hi(:); flipud(lo(:))], [0.75 0.85 1], 'EdgeColor', 'none');
hold on;
stairs(edges, [s.est, s.est(end)], 'b-');
plot([0, edges(end)], trial.stim_deg * [1 1], 'k--');
plot([0, edges(end)], [0 0], '-', 'Color', [0.6 0.6 0.6]);
ylabel('estimate (deg)');
legend({'+-1 SD', 'estimate', 'stimulus'}, 'Location', 'northeast');

ax{3} = subplot(4, 1, 3);
plot(d.t_x, d.x, '-', 'Color', [0.9 0.5 0.1]);
hold on;
plot([0, t_end], P.A_BOUND * [1 1], 'k-');
plot([0, t_end], [0 0], 'k-');
ylabel('decision variable x');
title(sprintf('Core: choice %+d at %.3f s', d.choice, d.t_dec));

ax{4} = subplot(4, 1, 4);
hold on;
for side = [1, -1]
    c = side * P.TARGET;
    if side * trial.stim_deg > 0
        col = [0.75 0.9 0.75];
    else
        col = [0.85 0.85 0.85];
    end
    fill([0, t_end, t_end, 0], [c - P.WIN, c - P.WIN, c + P.WIN, c + P.WIN], col, 'EdgeColor', 'none');
end
tm = pl.t_start + mv.t;
h1 = plot(tm, pl.p_aim_cm, 'k--');
h2 = plot(tm, mv.p_cm, 'r-', 'LineWidth', 1.2);
ylabel('hand (cm)');
xlabel('time from stimulus onset (s)');
o = trial.outcome;
if o.hit
    word = 'hit';
elseif o.correct
    word = 'miss';
else
    word = 'wrong target';
end
title(sprintf('Output: endpoint %.2f cm, %s', mv.endpoint_cm, word));
legend([h1, h2], {'plan', 'hand'}, 'Location', 'west');

for k = 1:4
    axes(ax{k});
    hold on;
    yl = ylim;
    % HandleVisibility off keeps these out of the legends above (MATLAB
    % adds lines plotted after a legend to it unless they are hidden).
    plot(d.t_dec * [1 1], yl, ':', 'Color', [0.4 0.4 0.4], 'HandleVisibility', 'off');
    plot(pl.t_start * [1 1], yl, ':', 'Color', [0.4 0.4 0.4], 'HandleVisibility', 'off');
    xlim([0, t_end]);
    hold off;
end
end
