function result = mrlfeBuildResult(configuration, solverResult, elapsedSeconds)
%MRLFEBUILDRESULT Normalize internal mRLFE output to the public result schema.

frequency_Hz = configuration.request.frequency_Hz(:);
phaseVelocity_mps = solverResult.Cp_mps(:);
validMask = logical(solverResult.validMask(:)) & isfinite(phaseVelocity_mps) & phaseVelocity_mps > 0;
phaseVelocity_mps(~validMask) = nan;

wavenumber_radpm = nan(size(phaseVelocity_mps));
wavenumber_radpm(validMask) = 2*pi*frequency_Hz(validMask) ./ phaseVelocity_mps(validMask);

quality = lamb.models.mrlfe.quality.mrlfeEvaluateBranchQuality(frequency_Hz, phaseVelocity_mps, validMask, configuration.qualityOptions);

result = struct();
result.model = "mrlfe";
result.branch = configuration.branch;
result.frequency_Hz = frequency_Hz;
result.phaseVelocity_mps = phaseVelocity_mps;
result.wavenumber_radpm = wavenumber_radpm;
result.validMask = validMask;
result.quality = quality;
result.termination = buildTermination(configuration, solverResult);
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

function termination = buildTermination(configuration, rawResult)
% The first cut along frequency defines the reported termination; cuts keeps
% every cut that rejected solver points, in that order.
termination = struct();
termination.applied = false;
termination.policy = configuration.terminationPolicy;
termination.reason = "none";
termination.firstRejectedIndex = NaN;
termination.firstRejectedFrequency_Hz = NaN;
termination.cuts = struct('policy', {}, 'reason', {}, ...
    'firstRejectedIndex', {}, 'firstRejectedFrequency_Hz', {});

for name = ["physicalCorridor", "adaptiveCut"]
    if isfield(rawResult.branchSolve, name) && ...
            isfinite(rawResult.branchSolve.(name).FirstCutIndex)
        termination.cuts(end+1, 1) = describeCut(rawResult.branchSolve.(name), rawResult);
    end
end
if isempty(termination.cuts)
    return;
end
[~, order] = sort([termination.cuts.firstRejectedFrequency_Hz]);
termination.cuts = termination.cuts(order);
termination.applied = true;
termination.reason = termination.cuts(1).reason;
termination.firstRejectedIndex = termination.cuts(1).firstRejectedIndex;
termination.firstRejectedFrequency_Hz = termination.cuts(1).firstRejectedFrequency_Hz;
end

function entry = describeCut(cut, rawResult)
% The frequency is the solver point where the cut starts. The index refers to
% the requested grid: its first point above the last solver point that is kept.
requestedIndex = 1;
if cut.FirstCutIndex > 1
    lastKept_Hz = rawResult.frequencySolve_Hz(cut.FirstCutIndex - 1);
    requestedIndex = find(rawResult.frequency_Hz > lastKept_Hz, 1, 'first');
end
if isempty(requestedIndex)
    requestedIndex = NaN;
end
entry = struct('policy', string(cut.PolicyName), 'reason', string(cut.CutReason), ...
    'firstRejectedIndex', requestedIndex, ...
    'firstRejectedFrequency_Hz', cut.FirstCutFrequency);
end
