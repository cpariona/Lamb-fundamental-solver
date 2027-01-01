function result = mrlfeBuildResult(configuration, problem, branch, elapsedSeconds)
%MRLFEBUILDRESULT Put the solved branch on the requested frequencies.
%
% BRANCH holds the roots on problem.frequencySolve_Hz. Speed and attenuation are
% interpolated linearly between solved points, and nothing is extrapolated, so
% that the frequencies above a lost root stay NaN.

frequency_Hz = problem.frequencyRequested_Hz;
phaseVelocity_mps = interpolateSolved(branch.Cp, problem.frequencySolve_Hz, frequency_Hz);
attenuation_Npm = interpolateSolved(branch.attenuation, problem.frequencySolve_Hz, frequency_Hz);
validMask = isfinite(phaseVelocity_mps);

result = struct();
result.model = "mrlfe";
result.branch = configuration.branch;
result.frequency_Hz = frequency_Hz;
result.phaseVelocity_mps = phaseVelocity_mps;
result.wavenumber_radpm = 2*pi*frequency_Hz ./ phaseVelocity_mps;
result.attenuation_Npm = attenuation_Npm;
result.validMask = validMask;
result.quality = lamb.models.mrlfe.quality.mrlfeEvaluateBranchQuality( ...
    frequency_Hz, phaseVelocity_mps, validMask, configuration.qualityOptions);
result.termination = buildTermination(problem, branch.cutIndex);
result.execution = struct( ...
    'requestedPreset', configuration.requestedPreset, ...
    'effectivePreset', configuration.effectivePreset, ...
    'elapsedSeconds', elapsedSeconds);
result.configuration = configuration.public;
result.diagnostics = struct( ...
    'requestedPointCount', numel(frequency_Hz), ...
    'solvePointCount', numel(problem.frequencySolve_Hz));
result.debug = struct( ...
    'frequencySolve_Hz', problem.frequencySolve_Hz, 'branchSolve', branch);
end

function valuesOut = interpolateSolved(valuesIn, frequencyIn, frequencyOut)
valid = isfinite(valuesIn);
if nnz(valid) < 2 % interp1 needs two points. One point only gives its own frequency.
    valuesOut = nan(size(frequencyOut));
    valuesOut(ismember(frequencyOut, frequencyIn(valid))) = valuesIn(valid);
else
    valuesOut = interp1(frequencyIn(valid), valuesIn(valid), frequencyOut, 'linear', nan);
end
end

function termination = buildTermination(problem, cutIndex)
% The branch only ends early where the root is lost. The frequency is the solver
% point where that happens. The index refers to the requested grid: its first
% point above the last solved one.
termination = struct('applied', false, 'reason', "none", ...
    'firstRejectedIndex', NaN, 'firstRejectedFrequency_Hz', NaN);
if isnan(cutIndex)
    return;
end
termination.applied = true;
termination.reason = "root_lost";
termination.firstRejectedFrequency_Hz = problem.frequencySolve_Hz(cutIndex);
lastSolved_Hz = max([0; problem.frequencySolve_Hz(1:cutIndex-1)]);
rejectedIndex = find(problem.frequencyRequested_Hz > lastSolved_Hz, 1);
if ~isempty(rejectedIndex) % The solver grid can extend beyond the requested one.
    termination.firstRejectedIndex = rejectedIndex;
end
end
