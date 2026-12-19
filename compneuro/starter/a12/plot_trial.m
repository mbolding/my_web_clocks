function plot_trial(ax_x, ax_p, rec, P, upto)
% PLOT_TRIAL  One trial in time, on two axes. rec is a struct with fields
%   x (decision path, one value per P.DT), a (bound), t_dec,
%   p (hand path from movement start, one value per P.DT), choice and
%   correct_side (+1 or -1); an empty rec ([]) draws empty axes. upto (s)
%   draws only up to that time, for replay_trial.
if nargin < 5, upto = []; end
cla(ax_x);
cla(ax_p);
if ~isempty(rec)
    t_x = (0:numel(rec.x) - 1) * P.DT;
    t_p = rec.t_dec + P.T0 + (0:numel(rec.p) - 1) * P.DT;
    t_end = t_p(end);
    if isempty(upto), lim = t_end; else, lim = upto; end
    sel = t_x <= lim;
    hold(ax_x, 'on');
    plot(ax_x, t_x(sel), rec.x(sel), 'b-', 'LineWidth', 0.8);
    plot(ax_x, [0 t_end], [rec.a rec.a], 'k-');
    plot(ax_x, [0 t_end], [0 0], 'k-');
    hold(ax_x, 'off');
    xlim(ax_x, [0 t_end]);
    ylim(ax_x, [-0.1 1.1] * rec.a);
    ymax = 100 * (P.TARGET + 3 * P.WIN);
    shade_band(ax_p, rec.t_dec, rec.t_dec + P.T0, -ymax, ymax, [0.93 0.93 0.93]);   % the latency T0
    for side = [1 -1]
        if side == rec.correct_side, c = [0.75 0.9 0.75]; else, c = [0.88 0.88 0.88]; end
        shade_band(ax_p, 0, t_end, 100 * (side * P.TARGET - P.WIN), 100 * (side * P.TARGET + P.WIN), c);
    end
    sel = t_p <= lim;
    hold(ax_p, 'on');
    plot(ax_p, t_p(sel), 100 * rec.p(sel), 'k-', 'LineWidth', 1.2);
    hold(ax_p, 'off');
    xlim(ax_p, [0 t_end]);
    ylim(ax_p, [-ymax ymax]);
    sides = {'left', '', 'right'};
    title(ax_x, sprintf('One trial: chose %s, correct was %s', sides{rec.choice + 2}, sides{rec.correct_side + 2}));
else
    title(ax_x, 'One trial (fill trial_rec in the loop)', 'Interpreter', 'none');
end
ylabel(ax_x, 'x');
ylabel(ax_p, 'hand (cm)');
xlabel(ax_p, 'time from the stimulus (s)');
end
