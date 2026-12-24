function m = bayes_predict(visual_deg, audio_deg, sigma_v, sigma_a)
% BAYES_PREDICT  The predicted mean response, w_V s_V + w_A s_A, on each trial with both.
w_v = bayes_weights(sigma_v, sigma_a);
m = w_v * visual_deg + (1 - w_v) * audio_deg;
end
