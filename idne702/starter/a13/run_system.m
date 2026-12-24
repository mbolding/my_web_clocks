function trial = run_system(stim_deg, seeds, core, P, LAYERS)
% RUN_SYSTEM  One trial, stimulus to reach to outcome. seeds is a struct
%   from stage_seeds (or one you built, to freeze some stages). core is the
%   core's state before the trial. LAYERS holds the function for each
%   layer. Returns a struct with every stage's output (parts, sens, dec,
%   plan, move, outcome) and the core's new state.
parts = LAYERS.parts(P, seeds.parts);
sens = LAYERS.inputs(stim_deg, parts, P, seeds.sensors);
dec = LAYERS.decide(sens, core, P, seeds.decision);
plan = LAYERS.plan(dec, P, seeds.plan);
move = LAYERS.move(plan, P, seeds.muscles, seeds.feedback);
if stim_deg > 0
    right = 1;                                  % the correct side
else
    right = -1;
end
outcome.correct = double(dec.choice == right);
outcome.hit = double(outcome.correct && abs(move.endpoint_cm - right * P.TARGET) <= P.WIN);
outcome.error_cm = move.endpoint_cm - dec.target_cm;
trial.stim_deg = stim_deg;
trial.parts = parts;
trial.sens = sens;
trial.dec = dec;
trial.plan = plan;
trial.move = move;
trial.outcome = outcome;
trial.core = LAYERS.learn(core, outcome, P);
end
