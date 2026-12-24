function fit = fit_lines(means, sds, peaks_by_size, n_boot)
% FIT_LINES  The line through zero and the line with an intercept.
%   fit = fit_lines(means, sds, peaks_by_size, n_boot)
%   A struct with k (the slope of the line through zero), intercept and
%   slope (the line with an intercept), and k_ci, intercept_ci and slope_ci,
%   each a 95% interval [low high]. peaks_by_size is a cell array with the
%   peaks of each size.
%
%   TODO: fit SD against mean by least squares, once as a line through the
%   origin (one parameter, k: minimize the squared error to find it) and
%   once as a line with an intercept; "The model" on the A10 page sets out
%   both. For the intervals, bootstrap. Repeat n_boot times: draw as many
%   peaks as each size has from its own peaks, with replacement (randi),
%   recompute each size's mean and SD, refit, and keep the results. Then
%   take the 2.5th and 97.5th percentiles of each. bootstrap_cis.m in the
%   A8 starter shows the pattern; copy percentile_95 from the end of it
%   (prctile needs a toolbox in MATLAB). Is zero inside the intercept's
%   interval?
fit.k = NaN;
fit.intercept = NaN;
fit.slope = NaN;
fit.k_ci = [NaN NaN];
fit.intercept_ci = [NaN NaN];
fit.slope_ci = [NaN NaN];
end
