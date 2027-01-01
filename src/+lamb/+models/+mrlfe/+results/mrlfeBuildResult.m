function result = mrlfeBuildResult(configuration, solverResult, elapsedSeconds)
%MRLFEBUILDRESULT Normalize internal mRLFE output to the public result schema.

frequency_Hz = configuration.request.frequency_Hz(:);
phaseVelocity_mps = solverResult.Cp_mps(:);
validMask = logical(solverResult.validMask(:)) & isfinite(phaseVelocity_mps) & phaseVelocity_mps > 0;
phaseVelocity_mps(~validMask) = nan;

wavenumber_radpm = nan(size(phaseVelocity_mps));
wavenumber_radpm(validMask) = 2*pi*frequency_Hz(validMask) ./ phaseVelocity_mps(validMask);
attenuation_Npm = nan(size(phaseVelocity_mps));
attenuation_Npm(validMask) = solverResult.branch.attenuation(validMask);

quality = lamb.models.mrlfe.quality.mrlfeEvaluateBranchQuality(frequency_Hz, phaseVelocity_mps, validMask, configuration.qualityOptions);

result = struct();
result.model = "mrlfe";
result.branch = configuration.branch;
result.frequency_Hz = frequency_Hz;
result.phaseVelocity_mps = phaseVelocity_mps;
result.wavenumber_radpm = wavenumber_radpm;
result.attenuation_Npm = attenuation_Npm;
result.validMask = validMask;
result.quality = quality;
result.termination = buildTermination(solverResult);
result.fallback = struct( ...
    'policy', configuration.fallbackPolicy, ...
    'applied', false, ...
    'reason', "none", ...
    'engine', "");
result.execution = struct( ...
    'engine', configuration.internalEngine, ...
    'requestedPreset', configuration.requestedPreset, ...
    'effectivePreset', configuration.effectivePreset, ...
    'internalEngine', configuration.internalEngine, ...
    'elapsedSeconds', elapsedSeconds);
result.configuration = configuration.public;
result.diagnostics = buildDiagnosticSummary(configuration, solverResult);
result.debug = struct('solverResult', solverResult);
end

function summary = buildDiagnosticSummary(configuration, rawResult)
summary = struct( ...
    'branch', configuration.branch, ...
    'internalEngine', configuration.internalEngine, ...
    'requestedPointCount', numel(configuration.request.frequency_Hz), ...
    'solvePointCount', numel(rawResult.frequencySolve_Hz), ...
    'requestedPreset', configuration.requestedPreset, ...
    'effectivePreset', configuration.effectivePreset);
end

function termination = buildTermination(rawResult)
% policy is "none" because no rule shortens the branch: it only ends where the
% root is lost. The frequency is the solver point where that happens. The index
% refers to the requested grid: its first point above the last solved one.
termination = struct('applied', false, 'policy', "none", 'reason', "none", ...
    'firstRejectedIndex', NaN, 'firstRejectedFrequency_Hz', NaN);

cutIndex = rawResult.branchSolve.cutIndex;
if isnan(cutIndex)
    return;
end
termination.applied = true;
termination.reason = "root_lost";
termination.firstRejectedFrequency_Hz = rawResult.frequencySolve_Hz(cutIndex);
lastSolved_Hz = max([0; rawResult.frequencySolve_Hz(1:cutIndex-1)]);
rejectedIndex = find(rawResult.frequency_Hz > lastSolved_Hz, 1);
if ~isempty(rejectedIndex) % The solver grid can extend beyond the requested one.
    termination.firstRejectedIndex = rejectedIndex;
end
end
