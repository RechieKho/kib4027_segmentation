
%% KIB4027 - Validate Method 1 Results
% Role B - Check all saved bladder segmentation masks

clc; clear; close all;

%% 1. Load project settings

addpath('..');

cfg = projectConfig();

ids = string(readTestCases(cfg));
ids = ids(:);

n = numel(ids);

fprintf('Total cases to check: %d\n\n', n);

%% 2. Prepare results

status = strings(n,1);
predictedVoxels = zeros(n,1);

%% 3. Check each case

for i = 1:n

    caseId = ids(i);

    % Load original MRI using Role A's function
    c = loadCase(cfg, caseId);

    % Find saved prediction
    maskFile = fullfile(cfg.maskDir, ...
        'method1', [char(caseId) '_pred.nii']);

    % Check whether file exists
    if ~isfile(maskFile)

        status(i) = "MISSING";
        fprintf('%s: MISSING MASK\n', caseId);
        continue;

    end

    % Read predicted mask
    try
        BW = niftiread(maskFile);
    catch
        status(i) = "READ ERROR";
        fprintf('%s: CANNOT READ MASK\n', caseId);
        continue;
    end

    % Check dimensions
    if ~isequal(size(BW), size(c.img))

        status(i) = "WRONG SIZE";
        fprintf('%s: WRONG DIMENSIONS\n', caseId);
        continue;

    end

    % Check binary values
    if ~all(BW(:) == 0 | BW(:) == 1)

        status(i) = "NOT BINARY";
        fprintf('%s: NOT BINARY\n', caseId);
        continue;

    end

    % Count predicted voxels
    predictedVoxels(i) = nnz(BW);

    % Check empty masks
    if predictedVoxels(i) == 0

        status(i) = "EMPTY";
        fprintf('%s: EMPTY MASK\n', caseId);

    else

        status(i) = "PASS";
        fprintf('%s: PASS (%d voxels)\n', ...
            caseId, predictedVoxels(i));

    end

end

%% 4. Summary

fprintf('\n===== METHOD 1 VALIDATION =====\n');

fprintf('Total cases: %d\n', n);
fprintf('Passed: %d\n', sum(status == "PASS"));
fprintf('Missing: %d\n', sum(status == "MISSING"));
fprintf('Wrong size: %d\n', sum(status == "WRONG SIZE"));
fprintf('Not binary: %d\n', sum(status == "NOT BINARY"));
fprintf('Empty masks: %d\n', sum(status == "EMPTY"));
fprintf('Read errors: %d\n', sum(status == "READ ERROR"));

%% 5. Save validation results

T = table(ids, status, predictedVoxels, ...
    'VariableNames', ...
    {'caseId','status','predictedVoxels'});

if ~isfolder(cfg.tableDir)
    mkdir(cfg.tableDir);
end

outputFile = fullfile(cfg.tableDir, ...
    'method1_validation.csv');

writetable(T, outputFile);

fprintf('\nValidation saved to:\n%s\n', outputFile);
