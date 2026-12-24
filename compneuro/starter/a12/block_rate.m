function r = block_rate(ok, block)
% BLOCK_RATE  The fraction of successes in each block of trials. ok holds
%   1, 0, or NaN for a trial not run; a block with any NaN gives NaN.
nb = floor(numel(ok) / block);
r = mean(reshape(ok(1:nb * block), block, nb), 1);
end
