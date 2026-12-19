function seeds = stage_seeds(run, P)
% STAGE_SEEDS  Seeds for run number RUN, one per stage, as a struct with
%   fields parts, sensors, decision, plan, muscles, feedback. Different runs
%   get different seeds; the same run number gives the same seeds. To
%   freeze a stage, give it the seed of one fixed run on every run. Each
%   stage seeds the generator with rng(seed) before it draws, so no two
%   stages share random numbers.
names = {'parts', 'sensors', 'decision', 'plan', 'muscles', 'feedback'};
for k = 1:numel(names)
    seeds.(names{k}) = mod(P.SEED + 7919 * run + 104729 * k, 2^32);
end
end
