function r = simulate_observer(visual_deg, audio_deg, sigma_v, sigma_a, sigma_click)
% SIMULATE_OBSERVER  One response per trial from the Bayesian observer.
%   r = simulate_observer(visual_deg, audio_deg, sigma_v, sigma_a, sigma_click)
%   x_V and x_A are the positions plus independent Gaussian noise, the
%   estimate is their weighted average, and click noise (which does not
%   combine) is added last. It uses randn, so seed with rng first if you
%   want the same draws again. sigma_click defaults to 0.
if nargin < 5
    sigma_click = 0;
end
w_v = bayes_weights(sigma_v, sigma_a);
x_v = visual_deg + sigma_v * randn(size(visual_deg));
x_a = audio_deg + sigma_a * randn(size(audio_deg));
r = w_v * x_v + (1 - w_v) * x_a + sigma_click * randn(size(visual_deg));
end
