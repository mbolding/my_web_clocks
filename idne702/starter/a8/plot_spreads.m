function plot_spreads(R)
% PLOT_SPREADS  sigma_V, sigma_A, measured and predicted sigma_VA, with 95%
% intervals, grouped by blur level, in the current axes. R is the struct
% array of results from a8_starter.m.
hold on;
keys = {'sigma_v', 'sigma_a', 'sigma_va', 'sigma_va_pred'};
names = {'vision', 'hearing', 'both', 'predicted'};
cols = [0.12 0.47 0.71; 0.84 0.15 0.16; 0 0 0; 0.17 0.63 0.17];
mks = {'o', 'o', 'o', 's'};
h = cell(1, 4);   % handles, joined for the legend (MATLAB and Octave alike)
for i = 1:numel(R)
    for j = 1:4
        h{j} = errbar_ci(i + (j - 2.5) * 0.16, R(i).(keys{j}), R(i).ci.(keys{j}), cols(j, :), mks{j});
    end
end
labels = cell(1, numel(R));
for i = 1:numel(R)
    labels{i} = sprintf('blur %g deg', R(i).blur);
end
set(gca, 'XTick', 1:numel(R), 'XTickLabel', labels);
xlim([0.4, numel(R) + 0.6]);
yl = ylim; ylim([0 max(1, yl(2))]);
ylabel('sigma, spread of responses (deg)');
title('Spread of responses, with 95% intervals');
legend([h{:}], names, 'Location', 'northwest');
end
