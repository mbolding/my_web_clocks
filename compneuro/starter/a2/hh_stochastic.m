function V = hh_stochastic(t, I, area, n_trials, seed, which)
% HH_STOCHASTIC  The Hodgkin-Huxley patch with a finite number of random channels.
%   V = hh_stochastic(t, I, area, n_trials, seed, which)
%   t, I: time points (ms, evenly spaced) and the input at each (uA/cm^2).
%   area: patch area in square micrometers, so it has round(60 area) sodium
%     and round(18 area) potassium channels.
%   n_trials: trials run side by side, each with its own random channels (default 1).
%   seed: seed for the random numbers, so a run can be repeated (default 0).
%   which: 'both' (both kinds random, the default), 'na' (sodium random,
%     potassium smooth) or 'k' (potassium random, sodium smooth).
%   Returns V, n_trials by numel(t), in mV.
%
%   Potassium channels are counted in 5 states, k = 0 to 4 open n gates;
%   only k = 4 conducts. Sodium channels are counted in 8 states, k = 0 to 3
%   open m gates with the h gate shut or open; only h open, k = 3 conducts. In each step a
%   channel moves to a neighboring state with probability (rate at the
%   voltage at the start of the step) times dt. The moves out of each state
%   are one multinomial draw, done as a chain of binomial draws
%   (binom_draw), all from the counts at the start of the step; then the
%   voltage is stepped with the new open fractions.
if nargin < 4 || isempty(n_trials), n_trials = 1; end
if nargin < 5 || isempty(seed), seed = 0; end
if nargin < 6 || isempty(which), which = 'both'; end
P = hh_params();
rng(seed);
dt = t(2) - t(1);
N_na = round(P.RHO_NA * area);
N_k = round(P.RHO_K * area);
[n0, m0, h0] = hh_steady(P.V_REST);
rand_na = strcmp(which, 'both') || strcmp(which, 'na');
rand_k = strcmp(which, 'both') || strcmp(which, 'k');

% Starting counts from the resting probabilities, drawn as a chain of binomials.
kk = 0:4;
pk = [1 4 6 4 1] .* n0 .^ kk .* (1 - n0) .^ (4 - kk);
km = 0:3;
pm = [1 3 3 1] .* m0 .^ km .* (1 - m0) .^ (3 - km);
pna = [pm * (1 - h0), pm * h0];
% S holds the counts, n_trials by 13: columns 1 to 5 are potassium, 6 to 9
% sodium with h shut and 10 to 13 sodium with h open.
S = [start_counts(N_k, pk, n_trials), start_counts(N_na, pna, n_trials)];
% The smooth gates, used for whichever kind is not random.
n = n0 * ones(n_trials, 1);
m = m0 * ones(n_trials, 1);
h = h0 * ones(n_trials, 1);

% How many gates in each state can open and can close, for each column.
up_k = rand_k * (4 - kk);  dn_k = rand_k * kk;
up_m = rand_na * [3 - km, 3 - km];  dn_m = rand_na * [km, km];
h_shut = rand_na * [zeros(1, 5), ones(1, 4), zeros(1, 4)];
h_open = rand_na * [zeros(1, 5), zeros(1, 4), ones(1, 4)];
% Where the moves go: one more open gate, one fewer, the h gate flipped.
up_from = [1:4, 6:8, 10:12];  up_to = up_from + 1;
dn_from = [2:5, 7:9, 11:13];  dn_to = dn_from - 1;

V = zeros(n_trials, numel(t));
V(:, 1) = P.V_REST;
for i = 1:numel(t) - 1
    v = V(:, i);
    [an, bn, am, bm, ah, bh] = hh_rates(v);
    p_up = [(an * dt) * up_k, (am * dt) * up_m];
    p_dn = [(bn * dt) * dn_k, (bm * dt) * dn_m];
    p_h = (ah * dt) * h_shut + (bh * dt) * h_open;
    go_up = binom_draw(S, p_up);
    left = S - go_up;
    go_dn = binom_draw(left, p_dn ./ (1 - p_up));
    left = left - go_dn;
    go_h = binom_draw(left, p_h ./ (1 - p_up - p_dn));
    S = left - go_h;
    S(:, up_to) = S(:, up_to) + go_up(:, up_from);
    S(:, dn_to) = S(:, dn_to) + go_dn(:, dn_from);
    S(:, 6:13) = S(:, 6:13) + go_h(:, [10:13, 6:9]);
    if rand_k
        frac_k = S(:, 5) / max(N_k, 1);
    else
        n = n + dt * (an .* (1 - n) - bn .* n);
        frac_k = n .^ 4;
    end
    if rand_na
        frac_na = S(:, 13) / max(N_na, 1);
    else
        m = m + dt * (am .* (1 - m) - bm .* m);
        h = h + dt * (ah .* (1 - h) - bh .* h);
        frac_na = m .^ 3 .* h;
    end
    I_ion = P.G_NA * frac_na .* (v - P.E_NA) + P.G_K * frac_k .* (v - P.E_K) ...
            + P.G_L * (v - P.E_L);
    V(:, i + 1) = v + dt * (I(i) - I_ion) / P.CM;
end
end

function C = start_counts(N, probs, n_trials)
% Multinomial counts (n_trials by numel(probs)) of N channels, as a chain of binomials.
probs = probs / sum(probs);
C = zeros(n_trials, numel(probs));
left = N * ones(n_trials, 1);
rest = 1;
for j = 1:numel(probs) - 1
    q = min(probs(j) / max(rest, eps), 1);
    C(:, j) = binom_draw(left, q * ones(n_trials, 1));
    left = left - C(:, j);
    rest = rest - probs(j);
end
C(:, end) = left;
end
