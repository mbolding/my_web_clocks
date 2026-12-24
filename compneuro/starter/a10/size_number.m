function n = size_number(label)
% SIZE_NUMBER  The size's rank from a label such as 's2_10cm' (2), for sorting.
tok = regexp(label, '^s(\d+)', 'tokens', 'once');
if isempty(tok)
    n = 0;
else
    n = str2double(tok{1});
end
end
