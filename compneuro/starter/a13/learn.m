function core = learn(core, outcome, P)
% LEARN  STAND-IN for the core layer's use of the outcome (A9): a reward
%   prediction error, rpe = hit - V, and V = V + ALPHA rpe.
rpe = outcome.hit - core.V;
core.V = core.V + P.ALPHA * rpe;
core.rpe = rpe;
end
