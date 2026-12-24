function plot_weights(R)
% PLOT_WEIGHTS  The stretch: measured slope against predicted w_V, one point
% per blur level, with 95% intervals both ways, in the current axes.
hold on;
plot([0 1], [0 1], '-', 'Color', [0.5 0.5 0.5]);
cols = blur_colors(numel(R));
h = cell(1, numel(R));   % handles, joined for the legend (MATLAB and Octave alike)
labels = cell(1, numel(R));
for i = 1:numel(R)
    x = R(i).w_pred;
    y = R(i).slope;
    xe = R(i).ci.w_pred;
    ye = R(i).ci.slope;
    if all(isfinite(xe))
        line(xe, [y y], 'Color', cols(i, :));
    end
    if all(isfinite(ye))
        line([x x], ye, 'Color', cols(i, :));
    end
    h{i} = plot(x, y, 'o', 'Color', cols(i, :), 'MarkerFaceColor', cols(i, :));
    labels{i} = sprintf('blur %g deg', R(i).blur);
end
xlim([0 1.05]); ylim([-0.1 1.15]);
xlabel('Predicted visual weight w_V');
ylabel('Measured visual weight (conflict slope)');
title('Does the weighting follow the blur?');
legend([h{:}], labels, 'Location', 'northwest');
end
