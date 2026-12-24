function passed = test_my_layer(filename, P, LAYERS)
% TEST_MY_LAYER  TODO 3: feed your layer a saved output of its real
%   neighbor and check what comes back. filename is the run your
%   neighbor's starter saved as a13_my_run.mat, which you put in this
%   folder as a13_neighbor_run.mat (so your own runs never overwrite it).
%   Then:
%     flat = load_boundaries(filename);
%     take the stage that feeds your layer with boundary_from_file
%       (inputs: 'parts'; core: 'sens' for LAYERS.decide, 'outcome' for
%       LAYERS.learn; output: 'dec'; parts: nothing feeds it, so test it
%       against what the inputs layer needs instead, with no file),
%     run your layer on it with fresh seeds from stage_seeds,
%     and check its output with check_boundary for the boundary it feeds.
%   A saved run holds every stage, so one file, from the neighbor before you
%   in the chain, is enough (for the core, the inputs student). No boundary
%   check covers learn: start it from struct('V', P.V0, 'rpe', 0), give it a
%   hit and a miss, and check that V and rpe go the way they should.
%   Return true if it passes, false if not. Returns [] until written.
passed = [];
end
