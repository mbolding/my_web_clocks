function [images, label] = load_images(P)
% LOAD_IMAGES  Contrast images for A4, as an N by N by n_images array, and a
% short description of where they came from. P.SOURCE chooses: 'auto' tries
% IMAGES_RAW.mat, then photos in a photos/ folder, then a SYNTHETIC 1/f image.
% Files are looked for in the current folder and in this file's folder.
folders = {pwd};
here = fileparts(mfilename('fullpath'));
if ~isempty(here) && ~strcmp(here, pwd)
    folders{end + 1} = here;
end

mat = '';
photos = {};
has_whitened = false;
for k = 1:numel(folders)
    if isempty(mat) && exist(fullfile(folders{k}, 'IMAGES_RAW.mat'), 'file')
        mat = fullfile(folders{k}, 'IMAGES_RAW.mat');
    end
    if exist(fullfile(folders{k}, 'IMAGES.mat'), 'file')
        has_whitened = true;
    end
    d = dir(fullfile(folders{k}, 'photos'));
    for j = 1:numel(d)
        [~, ~, ext] = fileparts(d(j).name);
        if ~d(j).isdir && any(strcmpi(ext, {'.jpg', '.jpeg', '.png'}))
            photos{end + 1} = fullfile(folders{k}, 'photos', d(j).name);
        elseif any(strcmpi(ext, {'.heic', '.heif'}))
            fprintf('  Skipping photos/%s: export it as JPEG or PNG first.\n', d(j).name);
        end
    end
end
photos = unique(photos);

if any(strcmp(P.SOURCE, {'auto', 'mat'})) && ~isempty(mat)
    s = load(mat);                     % MATLAB reads v5 and v7.3 files alike
    x = double(s.IMAGESr);             % 512 x 512 x 10
    images = zeros(size(x));
    for i = 1:size(x, 3)
        im = x(:, :, i) - mean(mean(x(:, :, i)));
        images(:, :, i) = P.CONTRAST_SD * im / std(im(:), 1);
    end
    label = 'IMAGES_RAW.mat (Olshausen and Field)';
    return;
end
if any(strcmp(P.SOURCE, {'auto', 'photos'})) && ~isempty(photos)
    images = zeros(P.N, P.N, 0);
    for j = 1:numel(photos)
        im = load_photo(photos{j}, P);
        if ~isempty(im)
            images(:, :, end + 1) = im;
        end
    end
    if size(images, 3) > 0
        label = sprintf('%d photos from photos/', size(images, 3));
        return;
    end
end
if has_whitened && isempty(mat)
    fprintf('  Found IMAGES.mat but not IMAGES_RAW.mat. IMAGES.mat is already whitened; download IMAGES_RAW.mat instead.\n');
end
fprintf('  No usable IMAGES_RAW.mat or photos found: using a SYNTHETIC 1/f test image.\n');
images = synthetic_image(P);
label = 'SYNTHETIC 1/f test image (not a natural image)';
end
