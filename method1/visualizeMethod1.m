
%% KIB4027 - Method 1 Visual Error Analysis
% Compare predicted bladder masks against ground truth

clc; clear; close all;

%% 1. Project setup

here = fileparts(mfilename('fullpath'));
addpath(fullfile(here, '..'));

cfg = projectConfig();

%% 2. Read evaluation results

% Read evaluation results
csvFile = fullfile(cfg.tableDir, ...
    'method1_preliminary_evaluation.csv');

opts = detectImportOptions(csvFile);
opts = setvartype(opts, 'caseId', 'string');

T = readtable(csvFile, opts);

% Find best, median and worst cases
[~, bestIdx] = max(T.Dice);
[~, worstIdx] = min(T.Dice);

medianDice = median(T.Dice);
[~, medianIdx] = min(abs(T.Dice - medianDice));

selectedIdx = [bestIdx, medianIdx, worstIdx];

caseLabels = {'Best Case', 'Median Case', 'Worst Case'};

%% 3. Visualise selected cases

for k = 1:3

    caseId = T.caseId(selectedIdx(k));

    % Load MRI and ground truth
    c = loadCase(cfg, caseId);

    I = c.img;
    GT = logical(c.bladder);

    % Load predicted mask
    maskFile = fullfile(cfg.maskDir, ...
        'method1', [char(caseId) '_pred.nii']);

    BW = logical(niftiread(maskFile));

    if ~isequal(size(I), size(GT), size(BW))
        error('Size mismatch for case %s', char(caseId));
    end

    %% Choose slice with largest ground truth bladder area

    gtAreaPerSlice = squeeze(sum(sum(GT, 1), 2));

    [~, s] = max(gtAreaPerSlice);

    imgSlice = I(:,:,s);
    gtSlice = GT(:,:,s);
    predSlice = BW(:,:,s);

    %% Display results

    figure('Name', caseLabels{k}, 'Color', 'w');

    subplot(1,3,1);
    imshow(imgSlice, []);
    title('Original MRI');

    subplot(1,3,2);
    imshow(imgSlice, []);
    hold on;
    visboundaries(gtSlice, 'Color', 'g', 'LineWidth', 1.5);
    hold off;
    title('Ground Truth (Green)');

    subplot(1,3,3);
    imshow(imgSlice, []);
    hold on;
    visboundaries(gtSlice, 'Color', 'g', 'LineWidth', 1.5);
    visboundaries(predSlice, 'Color', 'r', 'LineWidth', 1.5);
    hold off;
    title('GT (Green) vs Prediction (Red)');

    sgtitle(sprintf('%s | Case %s | Dice = %.4f | Slice %d', ...
        caseLabels{k}, caseId, T.Dice(selectedIdx(k)), s));

end
