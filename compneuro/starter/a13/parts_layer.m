function parts = parts_layer(P, seed)
% PARTS_LAYER  STAND-IN for the parts layer (A1 to A3). Returns what the
%   parts do to the sensory neurons: p_fail (release failure probability)
%   and jitter_s (spike timing jitter, s). Here they are fixed guesses; the
%   parts layer measures them from the A1 to A3 models. (seed is for a
%   parts layer that simulates; rng(seed) before drawing.)
parts.p_fail = P.P_FAIL;
parts.jitter_s = P.JITTER;
end
