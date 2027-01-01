clear; clc; close all;
repoRoot = fileparts(fileparts(fileparts(fileparts(mfilename('fullpath')))));
addpath(repoRoot);
addpath(fullfile(repoRoot, 'studies'));
configureStudyPath(repoRoot);
outputRoot = ""; % Temporary run. To keep results: an absolute folder outside the repository.

%RL_STUDY_THICKNESS_A0 Maintained full-thickness sensitivity study for Rayleigh-Lamb A0.
% Tables, workspace and figures go to <output root>/rayleigh_lamb/thickness_sweep/<run time>.

[sweepResults, sweepSummary, fig, outputFolder] = rlRunSensitivity( ...
    'thickness', 'A0', ...
    'AssignToBase', true, ...
    'WriteOutputs', true, ...
    'OutputRoot', outputRoot);

fprintf('\nA0 branch summary\n');
disp(sweepSummary);
fprintf('\nFiles written to:\n%s\n', outputFolder);

assignin('base', 'rlThicknessSweepA0Figure', fig);
