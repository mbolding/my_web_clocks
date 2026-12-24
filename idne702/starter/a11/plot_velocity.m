function plot_velocity(X, ests, labels, shown, P)
% PLOT_VELOCITY  x and y velocity against time for the reaches in shown,
%   one after another: the truth (thick gray) and each estimate in the cell
%   array ests, named by the cell array labels. Draws two subplots.
NB = P.NB;
t = (0:NB * numel(shown) - 1) * P.DT;
colors = [0.12 0.47 0.71; 1.0 0.5 0.05; 0.17 0.63 0.17];
names = {'x', 'y'};
for j = 1:2
    subplot(2, 1, j); cla; hold on
    tv = reshape(permute(X(shown, :, 2 + j), [2 1 3]), 1, []);
    plot(t, tv, 'Color', [0.6 0.6 0.6], 'LineWidth', 3);
    for e = 1:numel(ests)
        ev = reshape(permute(ests{e}(shown, :, 2 + j), [2 1 3]), 1, []);
        plot(t, ev, 'Color', colors(e, :), 'LineWidth', 1.2);
    end
    for i = 1:numel(shown) - 1
        plot([i i] * NB * P.DT, ylim, 'Color', [0.85 0.85 0.85]);
    end
    hold off
    xlim([0 t(end) + P.DT]);
    ylabel([names{j} ' velocity (cm/s)']);
    if j == 1
        legend([{'true'} labels], 'Location', 'northeast');
    end
end
xlabel('Time (s), 8 test reaches one after another');
end
