function P = a4_params()
% A4_PARAMS  The parameters of the A4 starter, the same as in a4_starter.py.
P.N = 512;              % images are N by N pixels
P.SOURCE = 'auto';      % 'auto' (the .mat file, then photos, then synthetic), 'mat', 'photos' or 'synthetic'
P.CONTRAST_SD = 0.35;   % RMS contrast given to IMAGES_RAW and the synthetic image
P.GAMMA = 2.2;          % phones store roughly luminance^(1/2.2); the loader undoes it

P.SIGMA_C = 1;          % center width, pixels
P.SIGMA_S = 4;          % surround width, pixels
P.W_C = 1;              % center weight
P.W_S = 0.9;            % surround weight (try 1)
P.KSIZE = 25;           % kernel is KSIZE by KSIZE pixels, about +-3 sigma_s
P.BORDER = floor(P.KSIZE / 2);   % pixels cropped from each edge after filtering (12)
P.THETA = 0;            % rectifier threshold, in the units of the drive g

P.F_EDGES = logspace(log10(0.004), log10(0.5), 25);     % ring edges, cycles per pixel
P.F_CENTERS = sqrt(P.F_EDGES(1:end-1) .* P.F_EDGES(2:end));   % ring centers (geometric mean)
P.FIT_LO = 0.01;        % range for fitting the input's slope, cycles per pixel
P.FIT_HI = 0.2;
P.BAND_GUESS = [0.016 0.063];   % the page's flat band for the table's values; find your own

P.SEED = 450;           % for the synthetic image
end
