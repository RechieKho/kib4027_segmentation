function bw = segmentBladderMethod1(c, params)
% Role B - Chan-Vese Active Contour bladder segmentation
% Input: c = MRI case, params = method settings
% Output: bw = 3D logical bladder mask

arguments (Input)
    c (1,1) BladderCase
    params (1,1) struct
end

arguments (Output)
    bw (:,:,:) logical
end

%% 1. Preprocessing

% Load MRI from Role A
I = c.img;

% Intensity normalisation (Role A's method)
win = intensityWindow(I);

I = (I - win(1)) / (win(2) - win(1));
I = min(max(I, 0), 1);

% Gaussian smoothing
I = imgaussfilt3(I, params.smoothSigma);

numSlices = size(I, 3);

fprintf('\nCase: %s\n', char(c.id));
fprintf('Total MRI slices: %d\n', numSlices);



%% 2. Save or reuse manual initialisation

% Folder for saved initialisation inputs
methodFolder = fileparts(mfilename('fullpath'));
projectFolder = fileparts(methodFolder);

initFolder = fullfile(projectFolder, ...
    'results', 'initializations', 'method1');

if ~isfolder(initFolder)
    mkdir(initFolder);
end

initFile = fullfile(initFolder, ...
    [char(c.id) '_initialization.mat']);

if strcmp(params.initializationMode, 'reuse') || ...
        (strcmp(params.initializationMode, 'auto') && isfile(initFile))

    % Load previously saved manual inputs
    if ~isfile(initFile)
        error('No saved initialization for this case');
    end

    load(initFile, 'middleSlice', ...
        'roiPosition', 'initialMask');

    fprintf('Loaded saved initialization for %s\n', ...
        char(c.id));

elseif strcmp(params.initializationMode, 'save') || ...
        (strcmp(params.initializationMode, 'auto') && ~isfile(initFile))

    %% Select starting slice

    slicesToView = unique(round( ...
        linspace(1, numSlices, 8)));

    figure;

    for i = 1:length(slicesToView)

        s = slicesToView(i);

        subplot(2,4,i);
        imshow(I(:,:,s), []);
        title(['Slice ', num2str(s)]);

    end

    middleSlice = input('Enter starting slice number: ');

    if isempty(middleSlice) || ...
            middleSlice < 1 || ...
            middleSlice > numSlices || ...
            middleSlice ~= floor(middleSlice)

        error('Invalid starting slice');
    end

    close;

    %% Draw rectangular ROI

    I_mid = I(:,:,middleSlice);

    figure;
    imshow(I_mid, []);
    title('Draw ROI around bladder, then double-click');

    h = drawrectangle;
    wait(h);

    roiPosition = h.Position;

    close;

    %% Draw initial contour

    figure;
    imshow(I_mid, []);
    title('Draw contour INSIDE bladder, then double-click');

    h = drawfreehand;
    wait(h);

    initialMask = createMask(h);

    close;

    % Save inputs for future runs
    save(initFile, 'middleSlice', ...
        'roiPosition', 'initialMask');

    fprintf('Initialization saved for %s\n', char(c.id));

else

    error('Use initializationMode = save, reuse or auto');

end


%% 3. Prepare ROI

% Start with the saved original rectangle
pos = roiPosition;

% Optional expansion for controlled experiments
padding = params.roiPadding;

x1 = max(1, floor(pos(1)) - padding);
y1 = max(1, floor(pos(2)) - padding);

x2 = min(size(I,2), ...
    ceil(pos(1) + pos(3)) + padding);

y2 = min(size(I,1), ...
    ceil(pos(2) + pos(4)) + padding);

if x1 > x2 || y1 > y2 || ...
        x1 > size(I,2) || y1 > size(I,1)

    error('Invalid ROI');
end


%% 4. Prepare initial contour

I_mid = I(:,:,middleSlice);

% Check saved mask dimensions
if ~isequal(size(initialMask), size(I_mid))
    error('Saved initial mask dimensions do not match MRI');
end

I_crop = I_mid(y1:y2, x1:x2);
mask_crop = initialMask(y1:y2, x1:x2);

if ~any(mask_crop(:))
    error('Initial contour is outside ROI');
end

fprintf('Starting slice: %d\n', middleSlice);
fprintf('ROI padding: %d pixels\n', padding);

%% 5. Active Contour on starting slice

BW_mid = activecontour(I_crop, mask_crop, ...
    params.iterations, 'Chan-Vese');

BW_mid = keepBladder(BW_mid, mask_crop);

if ~any(BW_mid(:))
    error('Starting slice segmentation is empty');
end

% Empty 3D output mask
bw = false(size(I));

% Store starting slice
bw(y1:y2, x1:x2, middleSlice) = BW_mid;


%% 6. Propagate towards earlier slices

previousMask = BW_mid;

for s = middleSlice-1 : -1 : 1

    I_crop = I(y1:y2, x1:x2, s);

    BW = activecontour(I_crop, previousMask, ...
        params.iterations, 'Chan-Vese');

    BW = keepBladder(BW, previousMask);

    % Calculate fraction of mask boundary touching ROI edge
perimeter = bwperim(BW);

edgePixels = nnz(perimeter(1,:)) + ...
             nnz(perimeter(end,:)) + ...
             nnz(perimeter(:,1)) + ...
             nnz(perimeter(:,end));

totalPerimeter = nnz(perimeter);

edgeFraction = edgePixels / max(totalPerimeter, 1);

fprintf('Slice %d: Edge fraction = %.3f\n', s, edgeFraction);

% Check whether the mask touches the ROI boundary
touchesEdge = any(BW(1,:)) || any(BW(end,:)) || ...
              any(BW(:,1)) || any(BW(:,end));

if touchesEdge
    fprintf('Warning: Slice %d touches ROI boundary\n', s);
end

    previousArea = nnz(previousMask);
    currentArea = nnz(BW);

    areaRatio = currentArea / max(previousArea, 1);

    if areaRatio < params.minAreaRatio || ...
            areaRatio > params.maxAreaRatio

        fprintf('Stopped at earlier slice %d\n', s);
        break;

    end

    if ~any(BW(:))
        break;
    end

    bw(y1:y2, x1:x2, s) = BW;

    previousMask = BW;

end


%% 7. Propagate towards later slices

previousMask = BW_mid;

for s = middleSlice+1 : numSlices

    I_crop = I(y1:y2, x1:x2, s);

    BW = activecontour(I_crop, previousMask, ...
        params.iterations, 'Chan-Vese');

    BW = keepBladder(BW, previousMask);

    % Calculate fraction of mask boundary touching ROI edge
perimeter = bwperim(BW);

edgePixels = nnz(perimeter(1,:)) + ...
             nnz(perimeter(end,:)) + ...
             nnz(perimeter(:,1)) + ...
             nnz(perimeter(:,end));

totalPerimeter = nnz(perimeter);

edgeFraction = edgePixels / max(totalPerimeter, 1);

fprintf('Slice %d: Edge fraction = %.3f\n', s, edgeFraction);

% Check whether the mask touches the ROI boundary
touchesEdge = any(BW(1,:)) || any(BW(end,:)) || ...
              any(BW(:,1)) || any(BW(:,end));

if touchesEdge
    fprintf('Warning: Slice %d touches ROI boundary\n', s);
end

    previousArea = nnz(previousMask);
    currentArea = nnz(BW);

    areaRatio = currentArea / max(previousArea, 1);

    if areaRatio < params.minAreaRatio || ...
            areaRatio > params.maxAreaRatio

        fprintf('Stopped at later slice %d\n', s);
        break;

    end

    if ~any(BW(:))
        break;
    end

    bw(y1:y2, x1:x2, s) = BW;

    previousMask = BW;

end


%% 8. Post-processing

% Keep the mask logical and in the original MRI dimensions
bw = logical(bw);

fprintf('Active Contour segmentation completed.\n');
fprintf('Predicted voxels: %d\n', nnz(bw));

end


%% Helper function

function BW_clean = keepBladder(BW, previousMask)

CC = bwconncomp(BW);

BW_clean = false(size(BW));

if CC.NumObjects == 0
    return;
end

overlap = zeros(CC.NumObjects, 1);

for k = 1:CC.NumObjects
    overlap(k) = nnz( ...
        previousMask(CC.PixelIdxList{k}));
end

[bestOverlap, idx] = max(overlap);

if bestOverlap > 0
    BW_clean(CC.PixelIdxList{idx}) = true;
end

end
