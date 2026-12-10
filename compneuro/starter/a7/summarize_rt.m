function G = summarize_rt(T, keep, instructions, levels)
% SUMMARIZE_RT  Accuracy and reaction time for every instruction and level.
%   G = summarize_rt(T, keep, instructions, levels) returns a struct array,
%   one element per condition present, with fields ins, level, rt_c and
%   rt_e (the kept correct and error reaction times in s), n (kept trials),
%   pc (proportion correct), mrt and vrt (mean and variance of the correct
%   RTs) and mrt_err (mean error RT), and prints them as a table.
G = struct('ins', {}, 'level', {}, 'rt_c', {}, 'rt_e', {}, 'n', {}, 'pc', {}, 'mrt', {}, 'vrt', {}, 'mrt_err', {});
fprintf('%11s %5s %4s %9s %8s %6s %13s\n', 'instruction', 'level', 'n', '% correct', 'mean RT', 'sd RT', 'mean error RT');
for i = 1:numel(instructions)
    for j = 1:numel(levels)
        k = keep & strcmp(T.instruction, instructions{i}) & T.level == levels(j);
        if ~any(k)
            continue
        end
        rt = T.rt_ms(k) / 1000;
        ok = T.correct(k) == 1;
        g.ins = instructions{i};
        g.level = levels(j);
        g.rt_c = rt(ok);
        g.rt_e = rt(~ok);
        g.n = sum(k);
        g.pc = mean(ok);
        g.mrt = NaN; g.vrt = NaN; g.mrt_err = NaN;
        if any(ok), g.mrt = mean(rt(ok)); end
        if sum(ok) > 1, g.vrt = var(rt(ok)); end
        if any(~ok), g.mrt_err = mean(rt(~ok)); end
        G(end + 1) = g; %#ok<AGROW>
        fprintf('%11s %5g %4d %9.1f %8.3f %6.3f %13.3f\n', g.ins, g.level, g.n, 100 * g.pc, g.mrt, sqrt(g.vrt), g.mrt_err);
    end
end
end
