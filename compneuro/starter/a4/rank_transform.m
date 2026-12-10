function r = rank_transform(g)
% RANK_TRANSFORM  Laughlin's nonlinearity: each pixel's rank among all
% pixels, divided by their number, so the output histogram is flat from 0 to 1.
[~, idx] = sort(g(:));
r = zeros(size(g));
r(idx) = (1:numel(g)) / numel(g);
end
