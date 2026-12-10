function sim = simulate_reaches(P, noise)
% SIMULATE_REACHES  Center-out reaches and cosine-tuned counts, the recipe
%   in "Building it" on the A11 background page. P holds the parameters set
%   at the top of a11_starter.m; noise is 'poisson' or 'gaussian' (Gaussian
%   counts with the Poisson mean and variance). Uses rand and randn, so seed
%   with rng first. Returns a struct with
%     X       (TRIALS, NB, 4): hand state per bin, [p_x p_y v_x v_y], position
%             at the end of the bin (cm), velocity averaged over it (cm/s)
%     Y       (TRIALS, NB + HIST, N_NEURONS): spike counts; Y(:, HIST + k, :)
%             is the bin at the same time as X(:, k, :)
%     target  (TRIALS, 1): target index 0 to 7 (direction target * 45 degrees)
%     b, m, theta (1, N_NEURONS): baseline, gain and preferred direction
N = P.N_NEURONS; NB = P.NB; HIST = P.HIST; DT = P.DT;
b = P.B_RANGE(1) + diff(P.B_RANGE) * rand(1, N);
m = P.M_RANGE(1) + diff(P.M_RANGE) * rand(1, N);
theta = 2 * pi * rand(1, N);
X = zeros(P.TRIALS, NB, 4);
Y = zeros(P.TRIALS, NB + HIST, N);
target = zeros(P.TRIALS, 1);
t_state = (0:NB - 1)' * DT;               % start of each state bin
t_count = ((0:NB + HIST - 1)' - HIST) * DT;  % start of each count bin
order = 0:P.N_TARGETS - 1;
for tr = 1:P.TRIALS
    if mod(tr - 1, P.N_TARGETS) == 0       % every block of 8 reaches visits each target once
        order = randperm(P.N_TARGETS) - 1;
    end
    target(tr) = order(mod(tr - 1, P.N_TARGETS) + 1);
    ang = 2 * pi * target(tr) / P.N_TARGETS;
    u = [cos(ang) sin(ang)];
    T = P.REACH * (0.9 + 0.2 * rand());
    onset = P.PRE + 0.1 * (rand() - 0.5);
    dist = @(t) P.DIST * minjerk((t - onset) / T);
    % hand state
    d1 = dist(t_state + DT);
    v = (d1 - dist(t_state)) / DT;
    X(tr, :, 1:2) = reshape(d1 * u, [1 NB 2]);
    X(tr, :, 3:4) = reshape(v * u, [1 NB 2]);
    % rates from the velocity LEAD later, then counts
    tl = t_count + P.LEAD;
    vl = (dist(tl + DT) - dist(tl)) / DT;
    lam = repmat(b, NB + HIST, 1) + repmat(m, NB + HIST, 1) .* ((vl * u(1)) * cos(theta) + (vl * u(2)) * sin(theta));
    mu = max(lam, 0) * DT;
    if strcmp(noise, 'poisson')
        c = poisson_counts(mu);
    else
        c = mu + sqrt(mu) .* randn(size(mu));
    end
    Y(tr, :, :) = reshape(c, [1 NB + HIST N]);
end
sim = struct('X', X, 'Y', Y, 'target', target, 'b', b, 'm', m, 'theta', theta);
end
