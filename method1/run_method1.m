%% KIB4027 Assignment - Task 2: Segmentation Method 1
% Role B - Semi-automatic Chan-Vese Active Contour

clear; close all; clc;

disp('METHOD 1 SCRIPT STARTED');

%% 1. Method settings

methodName = 'method1';

params = struct();

% Active Contour settings
params.smoothSigma = 1;
params.iterations = 200;

% Propagation stopping rule
params.minAreaRatio = 0.3;
params.maxAreaRatio = 2.0;

% Manual initialisation
% 'auto' reuses saved initialisation when available
params.initializationMode = 'auto';
params.roiPadding = 0;

%% 2. Project paths

here = fileparts(mfilename('fullpath'));

addpath(fullfile(here, '..'));
addpath(here);

cfg = projectConfig();

%% 3. Select MRI cases

ids = string(readTestCases(cfg));
ids = ids(:);

n = numel(ids);

%% 4. Prepare output folder

maskFolder = fullfile(cfg.maskDir, methodName);

if ~isfolder(maskFolder)
    mkdir(maskFolder);
end

%% 5. Run segmentation

for i = 1:n

    caseId = ids(i);

    fprintf('\nCase %d/%d: %s\n', i, n, caseId);

    % Skip cases that already have a prediction
    outputFile = fullfile(maskFolder, ...
        [char(caseId) '_pred.nii']);

    if isfile(outputFile)

        fprintf('Skipping %s: mask already exists.\n', ...
            caseId);

        continue;
    end

    % Load MRI
    c = loadCase(cfg, caseId);

    % Run semi-automatic Chan-Vese segmentation
    tic;
    bw = segmentBladderMethod1(c, params);
    elapsedTime = toc;

    % Save predicted mask
    savePredictedMask(cfg, c, methodName, bw);

    fprintf('Completed %s in %.1f seconds.\n', ...
        caseId, elapsedTime);

end

%% 6. Summary

completed = 0;

for i = 1:n

    outputFile = fullfile(maskFolder, ...
        [char(ids(i)) '_pred.nii']);

    if isfile(outputFile)
        completed = completed + 1;
    end

end

fprintf('\nMETHOD 1 FINISHED\n');
fprintf('Completed masks: %d/%d\n', completed, n);
fprintf('Mask folder: %s\n', maskFolder);
fprintf('Runtime benchmark: method1_algorithm_benchmark.csv\n');
