function I = make_constant_input(mu, n_steps)
% MAKE_CONSTANT_INPUT  A constant input of mu mV at every step (a row vector).
I = mu * ones(1, n_steps);
end
