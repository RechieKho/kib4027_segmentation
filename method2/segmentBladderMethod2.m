function bw = segmentBladderMethod2(c, params)
%SEGMENTBLADDERMETHOD2 Technique 2 (Role C): MRSegmentator (pretrained nnU-Net, fully automatic).
%   bw = segmentBladderMethod2(c, params) segments the bladder in one case.
%
%   MRSegmentator is a Python tool, called from MATLAB through the command
%   line. Output is cached per case in params.cacheDir so an interrupted run
%   resumes without recomputing.
%
%   INPUT
%     c       BladderCase from loadCase. Only c.id, c.img, c.info are used.
%             c.labels and c.bladder (ground truth) are NOT used.
%     params  struct set in run_method2.m (exe, cpuOnly, bladderLabel,
%             cacheDir, keepLargest, fillHoles)
%
%   OUTPUT
%     bw      logical, size(bw) == size(c.img), native voxel order, true = bladder.

arguments (Input)
    c (1,1) BladderCase
    params (1,1) struct
end
arguments (Output)
    bw (:,:,:) logical
end

caseId  = char(c.id);
imgFile = char(c.info.Filename);
[~, nm, ext] = fileparts(imgFile);
if strcmpi(ext, '.gz'), [~, nm] = fileparts(nm); end
outDir   = fullfile(char(params.cacheDir), caseId);
predFile = fullfile(outDir, [nm '_seg.nii']);

%% 1. Preprocessing
% MRSegmentator expects the original scanner intensities and handles its own
% resampling and normalisation, so the raw NIfTI is passed in unchanged.
if ~isfile(imgFile)
    error('Image file not found for case %s: %s', caseId, imgFile);
end

%% 2. Segmentation (pretrained deep learning model)
if ~isfile(predFile)
    if ~isfolder(outDir), mkdir(outDir); end
    cmd = sprintf('"%s" -i "%s" --outdir "%s"', char(params.exe), imgFile, outDir);
    if params.cpuOnly, cmd = [cmd ' --cpu_only']; end
    fprintf('  Running MRSegmentator on %s ...\n', caseId);
    t0 = tic;
    [status, out] = system(cmd);
    elapsed = toc(t0);
    if status ~= 0 || ~isfile(predFile)
        error('MRSegmentator failed for case %s (status %d):\n%s', caseId, status, out);
    end
    writematrix(elapsed, fullfile(outDir, 'runtime_s.txt'));   % model run time, for the report
else
    fprintf('  Using cached MRSegmentator output for %s\n', caseId);
end

seg = niftiread(predFile);
raw = (seg == params.bladderLabel);          % label 24 = urinary_bladder

% The output must be on the same voxel grid as the input image.
if ~isequal(size(raw), size(c.img))
    error(['Case %s: MRSegmentator output is %s but the image is %s. ' ...
           'Check orientation/resampling before continuing.'], ...
          caseId, mat2str(size(raw)), mat2str(size(c.img)));
end

%% 3. Post-processing
bw = raw;
if params.keepLargest && any(bw(:))
    % Keep the largest 3-D connected component (removes small false positives)
    cc = bwconncomp(bw, 26);
    [~, kMax] = max(cellfun(@numel, cc.PixelIdxList));
    bw = false(size(bw));
    bw(cc.PixelIdxList{kMax}) = true;
end
if params.fillHoles
    % Fill holes slice by slice
    for k = 1:size(bw, 3)
        bw(:, :, k) = imfill(bw(:, :, k), 'holes');
    end
end
end
