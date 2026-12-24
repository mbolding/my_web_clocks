function plot_summary(G, instructions, levels, P)
% PLOT_SUMMARY  Percent correct and mean correct RT against level, one line
%   per instruction (filled), in two subplots of the current figure. With P
%   (a struct array with fields ins, v (one per level in levels), a, ter),
%   the model's closed forms are drawn as open circles.
if nargin < 4
    P = [];
end
cols = get(0, 'defaultaxescolororder');
for i = 1:numel(instructions)
    col = cols(mod(i - 1, size(cols, 1)) + 1, :);
    g = G(strcmp({G.ins}, instructions{i}));
    lv = [g.level];
    subplot(1, 2, 1); hold on
    plot(lv, 100 * [g.pc], 'o-', 'Color', col, 'MarkerFaceColor', col);
    subplot(1, 2, 2); hold on
    plot(lv, [g.mrt], 'o-', 'Color', col, 'MarkerFaceColor', col);
    if ~isempty(P)
        p = P(strcmp({P.ins}, instructions{i}));
        v = zeros(size(lv));
        for k = 1:numel(lv)
            v(k) = p.v(levels == lv(k));
        end
        subplot(1, 2, 1);
        plot(lv, 100 * ddm_pc(v, p.a), 'o', 'Color', col, 'MarkerSize', 10);
        subplot(1, 2, 2);
        plot(lv, ddm_tdec(v, p.a) + p.ter, 'o', 'Color', col, 'MarkerSize', 10);
    end
end
subplot(1, 2, 1);
ylabel('Percent correct'); xlabel('Level (% of dots on the correct side)');
set(gca, 'XTick', levels);
title('Filled: data; open: model');
subplot(1, 2, 2);
ylabel('Mean correct RT (s)'); xlabel('Level (% of dots on the correct side)');
set(gca, 'XTick', levels);
title(['Lines: ' strjoin(instructions, ', ')]);
end
