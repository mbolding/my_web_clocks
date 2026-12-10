function plot_failures(n_list, frac, se, style, tol)
% PLOT_FAILURES  Failure fraction against the number of synapses, on a log
%   axis, with the tolerance tol drawn as a dotted line. Adds to the current
%   axes (call hold off and cla yourself to start again).
%
%   n_list  numbers of synapses
%   frac    failure fraction at each
%   se      standard errors, or [] for none (a formula)
%   style   a line style such as 'o' for points or '-' for a formula
%   tol     the tolerance (default 0.01)
%   Points with no failures seen (frac = 0) cannot go on a log axis and are
%   left out. Add a legend afterward if you want one.
if nargin < 3, se = []; end
if nargin < 4 || isempty(style), style = 'o'; end
if nargin < 5 || isempty(tol), tol = 0.01; end
P = a3_params();
n_list = n_list(:)';
frac = frac(:)';
ok = isfinite(frac) & (frac > 0);
hold on
if any(ok)
    if ~isempty(se)
        se = se(:)';
        lo = min(se(ok), frac(ok) * 0.999);   % keep the bar above zero
        plot(n_list(ok), frac(ok), style, 'MarkerSize', 4);
        x = n_list(ok);
        y = frac(ok);
        hi = se(ok);
        plot([x; x], [y - lo; y + hi], '-', 'Color', [0.4 0.4 0.4]);
    else
        plot(n_list(ok), frac(ok), style, 'LineWidth', 1.2);
    end
end
plot([0 P.N_MAX + 5], [tol tol], ':', 'Color', [0.5 0.5 0.5]);
set(gca, 'YScale', 'log');
xlim([0 P.N_MAX + 5]);
ylim([1e-4 1.2]);
xlabel('number of synapses, N');
ylabel('failure fraction');
end
