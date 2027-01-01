clear; clc; close all;
repoRoot = fileparts(fileparts(fileparts(fileparts(mfilename('fullpath')))));
addpath(repoRoot);
addpath(fullfile(repoRoot, 'studies'));
configureStudyPath(repoRoot);
outputRoot = ""; % Temporary run. To keep results: an absolute folder outside the repository.

%MRLFE_STUDY_ETAS_A0LIKE Maintained shear-viscosity sensitivity study for mRLFE A0-like.
% Tables, workspace and figures go to <output root>/mrlfe/etaS_sweep/<run time>.

[sweepResults, sweepSummary, fig, outputFolder] = mrlfeRunSensitivity( ...
    'viscosity', 'A0Like', ...
    'AssignToBase', true, ...
    'WriteOutputs', true, ...
    'OutputRoot', outputRoot);

fprintf('\nBranch summary\n');
disp(sweepSummary);
fprintf('\nFiles written to:\n%s\n', outputFolder);
