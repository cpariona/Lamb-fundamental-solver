function test_mrlfe_production_core_contract()
%TEST_MRLFE_PRODUCTION_CORE_CONTRACT Validate production-core ownership and metadata.

fprintf('\nRunning mRLFE production core contract test...\n');
fprintf('---------------------------------------------\n');

request = localRequest("A0Like", 0.05, "fast", "physicalTail");
result = lamb.models.mrlfe.mrlfeSolve(request);
assert(result.execution.internalEngine == "viscoelastic_adaptive", ...
    'Effective engine name must be neutral for viscoelastic cases.');
assert(~contains(result.execution.internalEngine, "Fit") && ...
    ~contains(result.execution.internalEngine, "GUI") && ...
    ~contains(result.execution.internalEngine, "Unified"), ...
    'Effective engine must not expose historical route naming.');
assert(result.execution.requestedPreset == "fast", 'Requested preset metadata changed.');
assert(result.execution.effectivePreset == "fast", 'Effective preset metadata changed.');
assert(result.fallback.applied == false, 'Production core must not apply fallback.');

elastic = lamb.models.mrlfe.mrlfeSolve(localRequest("S0Like", 0, "fast", "none"));
assert(elastic.execution.internalEngine == "elastic_adaptive", ...
    'Effective engine name must be neutral for zero-viscosity cases.');

assertTrackerSettings(elastic, 1e-4, 0.35, 55, 0.18, false);
assertTrackerSettings(result, 1e-3, 0.45, 45, 0.12, true);
assertTrackerSettings(lamb.models.mrlfe.mrlfeSolve(localRequest("S0Like", 0.05, "fast", "none")), ...
    1e-3, 0.35, 55, 0.18, false);
assertTrackerLifecycle();

fprintf('mRLFE production core contract test passed.\n');
end

function assertTrackerSettings(result, residualTolerance, residualWeight, predictionWeight, maxChange, valleyFallback)
% Effective settings of the three tracking regimes with the fast preset.
tracker = result.debug.solverResult.branchSolve.dpOptions;
assert(tracker.edgeGuardPoints == 4 && tracker.cpScanPoints == 100 && ...
    tracker.rescueCpScanPoints == 260 && isequal(tracker.windows, [0.20 0.40 0.80]), ...
    'The tracker must use the edge guard, scans and windows of the resolved configuration.');
assert(tracker.residualTolerance == residualTolerance && ...
    tracker.residualWeight == residualWeight && ...
    tracker.predictionWeight == predictionWeight && ...
    tracker.maxJumpRelative == maxChange && tracker.maxPredictionError == maxChange && ...
    tracker.allowValleyFallback == valleyFallback, ...
    'Effective tracker settings changed for this branch and viscosity.');
end

function assertTrackerLifecycle()
trackerPath = which('lamb.models.mrlfe.tracking.mrlfeTrackBranchAdaptive');
code = executableMatlabText(fileread(trackerPath));
flat = regexprep(code, '\s+', ' ');

assert(~isempty(regexp(flat, ...
    'needsRescue\s*=\s*tracker\.rescueCpScanPoints\s*>\s*tracker\.cpScanPoints\s*&&\s*\(~best\.valid\s*\|\|\s*best\.type\s*==\s*"valleyFallback"\)', 'once')), ...
    'Dense rescue must remain limited to invalid or valley-fallback coarse candidates.');

selectionPosition = regexp(code, '\<chooseBestCandidate\s*\(', 'once');
selectedRefinementPosition = regexp(code, ...
    'lamb\.models\.mrlfe\.tracking\.mrlfeRefineSelectedCandidate\s*\(', 'once');
assert(isscalar(selectionPosition) && isscalar(selectedRefinementPosition) && ...
    selectedRefinementPosition > selectionPosition, ...
    'mRLFE must select a discrete candidate before refining only that candidate.');
assert(~isempty(regexp(flat, ...
    'firstAllowed\s*=\s*1\s*\+\s*tracker\.edgeGuardPoints', 'once')) && ...
    ~isempty(regexp(flat, ...
    'lastAllowed\s*=\s*numel\(residual\)\s*-\s*tracker\.edgeGuardPoints', 'once')), ...
    'Candidate discovery must apply the edge guard at both scan boundaries.');
end

function text = executableMatlabText(text)
text = regexprep(text, '%\{[\s\S]*?%\}', ' ');
text = regexprep(text, '%[^\r\n]*', ' ');
text = regexprep(text, '\.\.\.[^\r\n]*', ' ');
end

function request = localRequest(branch, etaS, preset, terminationPolicy)
request = struct();
request.branch = string(branch);
request.frequency_Hz = linspace(1000, 6000, 10).';
request.material = struct('mu_Pa', 75e3, 'etaS_Pas', etaS, 'rho_kgm3', 1000, 'nu', 0.4999);
request.geometry = struct('thickness_m', 0.5e-3);
request.fluid = struct('density_kgm3', 1000, 'soundSpeed_mps', 1500);
request.numerics = struct('preset', string(preset));
request.selection = struct('strategy', "adaptive");
request.termination = struct('policy', string(terminationPolicy));
request.fallback = struct('policy', "none");
end
