function [sigma, slope, intercept] = estimate_sigma(stim_deg, resp_deg)
% ESTIMATE_SIGMA  sigma, slope and intercept for one single-sense condition.
%   [sigma, slope, intercept] = estimate_sigma(stim_deg, resp_deg)
%
% TODO: regress the responses on the true positions (polyfit with degree 1
% is enough). The slope says whether you compress or stretch space; the
% standard deviation of the residuals divided by the slope is the
% condition's sigma in stimulus units (see "Estimate each sense's noise" on
% the background page). When the positions span not much more than the
% noise, as they often do for sound alone, the slope itself is uncertain
% and so is this ratio: compare it with the standard deviation of response
% minus position, and on a narrow screen (a phone held upright) expect it
% to fail.
sigma = NaN;
slope = NaN;
intercept = NaN;
end
