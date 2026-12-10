function plot_run(ax_u, ax_r, upd, upd_label, ok_with, ok_without, block)
% PLOT_RUN  Top axes: the quantity the outcome feedback updates (one value
%   per trial, for example A or the bound a). Bottom axes: the success rate
%   in blocks, with the update (solid) and without it (dashed).
n = 1:numel(upd);
cla(ax_u);
if any(isfinite(upd)), plot(ax_u, n, upd, 'b-'); end
ylabel(ax_u, upd_label);
xlim(ax_u, [0 numel(upd) + 1]);
r_with = block_rate(ok_with, block);
r_without = block_rate(ok_without, block);
mid = ((1:numel(r_with)) - 0.5) * block;
cla(ax_r);
hold(ax_r, 'on');
h = [];
labels = {};
if any(isfinite(r_with))
    h(end + 1) = plot(ax_r, mid, r_with, 'bo-');
    labels{end + 1} = 'with the update';
end
if any(isfinite(r_without))
    h(end + 1) = plot(ax_r, mid, r_without, 's--', 'Color', [0.5 0.5 0.5]);
    labels{end + 1} = 'without';
end
hold(ax_r, 'off');
ylim(ax_r, [0 1.05]);
xlim(ax_r, [0 numel(upd) + 1]);
xlabel(ax_r, 'trial');
ylabel(ax_r, sprintf('success rate, blocks of %d', block));
if ~isempty(h), legend(ax_r, h, labels, 'Location', 'southeast'); end
end
