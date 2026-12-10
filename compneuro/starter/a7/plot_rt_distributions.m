function plot_rt_distributions(G, instructions, levels, P, labels, edges, n_sim, seed)
% PLOT_RT_DISTRIBUTIONS  One subplot per condition (instructions down,
%   levels across) of the current figure: the correct RTs as a histogram
%   pointing up and the errors pointing down, as proportions of all kept
%   trials, and the model at P (struct array: ins, v per level, a, ter)
%   simulated with n_sim trials and the given seed, binned with the same
%   edges, as a line. labels is a cell array, one legend label per
%   instruction.
centers = (edges(1:end - 1) + edges(2:end)) / 2;
cols = get(0, 'defaultaxescolororder');
nr = numel(instructions);
nc = numel(levels);
for r = 1:nr
    col = cols(mod(r - 1, size(cols, 1)) + 1, :);
    p = P(strcmp({P.ins}, instructions{r}));
    for c = 1:nc
        k = find(strcmp({G.ins}, instructions{r}) & [G.level] == levels(c));
        if isempty(k)
            continue
        end
        g = G(k);
        subplot(nr, nc, (r - 1) * nc + c); hold on
        up = hist_props(g.rt_c, edges, g.n);
        dn = hist_props(g.rt_e, edges, g.n);
        bar(centers, up, 1, 'FaceColor', [0.75 0.75 0.75], 'EdgeColor', [0.55 0.55 0.55]);
        bar(centers, -dn, 1, 'FaceColor', [0.85 0.85 0.85], 'EdgeColor', [0.55 0.55 0.55]);
        rng(seed);
        [rt, ok] = simulate_ddm(p.v(c), p.a, p.ter, n_sim);
        n_ok = sum(~isnan(rt));
        h = plot(centers, hist_props(rt(ok), edges, n_ok), '-', 'Color', col, 'LineWidth', 1.8);
        plot(centers, -hist_props(rt(~ok & ~isnan(rt)), edges, n_ok), '-', 'Color', col, 'LineWidth', 1.8);
        plot(edges([1 end]), [0 0], 'k-', 'HandleVisibility', 'off');
        legend(h, labels{r}, 'Location', 'northeast');
        xlim(edges([1 end]));
        title(sprintf('%s, level %g: %.0f%% correct, n = %d', g.ins, g.level, 100 * g.pc, g.n));
        xlabel('Reaction time (s)');
        if c == 1
            ylabel('Proportion (errors below 0)');
        end
    end
end
end
