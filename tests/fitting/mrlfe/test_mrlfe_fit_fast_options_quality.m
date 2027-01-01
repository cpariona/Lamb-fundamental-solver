function test_mrlfe_fit_fast_options_quality()
%TEST_MRLFE_FIT_FAST_OPTIONS_QUALITY Validate fast fitting options and public-solver quality metadata.

fprintf('\nRunning mRLFE fast fitting option quality test...\n');
fprintf('------------------------------------------------\n');

branchName = "A0Like";
etaS = 0.0;
params = lamb.fitting.mrlfe.mrlfeDefaultFitParameters();
params.mu = 75e3;
params.thickness = 0.50e-3;
params.rho = 1070;
params.nu = 0.4999;
params.etaS = etaS;
frequency_Hz = linspace(1000, 8000, 10).';

fastOptions = lamb.fitting.mrlfe.mrlfeDefaultFitOptions(branchName, 'EtaS', etaS);
fastOptions.mrlfeNumericalPreset = "fast";
fastOptions.forwardModel = struct( ...
    'gridPolicy', "fitOptimized", ...
    'minimumPointCount', 12, ...
    'maximumPointCount', 40, ...
    'maximumStep_Hz', 250);

[CpFast_mps, rawFast] = lamb.fitting.mrlfe.mrlfeEvaluateFitModel(params, frequency_Hz, branchName, fastOptions);
request = lamb.models.mrlfe.configuration.mrlfeBuildSolveRequest(params, frequency_Hz, branchName, fastOptions);
request.numerics.frequencySolveOverride_Hz = rawFast.frequencySolve_Hz;
directSameFitGrid = lamb.models.mrlfe.mrlfeSolve(request);

validSameFitGrid = rawFast.validMask(:) & directSameFitGrid.validMask(:) & ...
    isfinite(CpFast_mps(:)) & isfinite(directSameFitGrid.phaseVelocity_mps(:));
assert(any(validSameFitGrid), ...
    'Public and direct fit-optimized routes must share valid requested frequencies.');

sameFitGridDiff_mps = CpFast_mps(validSameFitGrid) - ...
    directSameFitGrid.phaseVelocity_mps(validSameFitGrid);
sameFitGridRmse_mps = sqrt(mean(sameFitGridDiff_mps.^2));
sameFitGridMaxAbs_mps = max(abs(sameFitGridDiff_mps));
sameFitGridMaxRel = max(abs(sameFitGridDiff_mps) ./ ...
    max(abs(directSameFitGrid.phaseVelocity_mps(validSameFitGrid)), eps));

numericalPresetOptions = fastOptions;
numericalPresetOptions.forwardModel = struct('gridPolicy', "numericalPreset");
[CpNumericalPreset_mps, rawNumericalPreset] = lamb.fitting.mrlfe.mrlfeEvaluateFitModel( ...
    params, frequency_Hz, branchName, numericalPresetOptions);
directNumericalPresetRequest = lamb.models.mrlfe.configuration.mrlfeBuildSolveRequest( ...
    params, frequency_Hz, branchName, numericalPresetOptions);
directNumericalPreset = lamb.models.mrlfe.mrlfeSolve(directNumericalPresetRequest);
validNumericalPreset = rawNumericalPreset.validMask(:) & ...
    directNumericalPreset.validMask(:) & isfinite(CpNumericalPreset_mps(:)) & ...
    isfinite(directNumericalPreset.phaseVelocity_mps(:));
assert(any(validNumericalPreset), ...
    'Public and direct numerical-preset routes must share valid requested frequencies.');
numericalPresetDiff_mps = CpNumericalPreset_mps(validNumericalPreset) - ...
    directNumericalPreset.phaseVelocity_mps(validNumericalPreset);

crossPolicyValid = rawFast.validMask(:) & rawNumericalPreset.validMask(:) & ...
    isfinite(CpFast_mps(:)) & isfinite(CpNumericalPreset_mps(:));
assert(any(crossPolicyValid), ...
    'Fit-optimized and numerical-preset routes must share valid requested frequencies.');
crossPolicyDiff_mps = CpFast_mps(crossPolicyValid) - ...
    CpNumericalPreset_mps(crossPolicyValid);
crossPolicyRmse_mps = sqrt(mean(crossPolicyDiff_mps.^2));
crossPolicyMaxAbs_mps = max(abs(crossPolicyDiff_mps));
crossPolicyMaxRel = max(abs(crossPolicyDiff_mps) ./ ...
    max(abs(CpNumericalPreset_mps(crossPolicyValid)), eps));

assert(rawFast.fitGrid.gridPolicy == "fitOptimized", ...
    'Repeated mRLFE fitting evaluations must disclose fitOptimized grid policy.');
assert(rawNumericalPreset.fitGrid.gridPolicy == "numericalPreset", ...
    'Requested-curve evaluations must disclose numericalPreset grid policy.');
assert(all(ismember(frequency_Hz, rawFast.frequencySolve_Hz)), ...
    'The fit-optimized solve grid must preserve every requested frequency.');
assert(numel(rawFast.frequencySolve_Hz) <= fastOptions.forwardModel.maximumPointCount, ...
    'The fit-optimized solve grid must respect its configured point bound.');
assert(rawFast.modelResult.execution.requestedPreset == "fast", ...
    'mRLFE fitting evaluation should request the public fast preset.');
assert(rawFast.modelResult.execution.effectivePreset == "fast", ...
    'mRLFE fitting evaluation should use the public fast preset.');
assert(rawFast.modelResult.quality.validCount == nnz(rawFast.validMask) && ...
    rawFast.modelResult.quality.pointCount == numel(rawFast.validMask), ...
    'Public fast fitting quality counts must describe the returned requested-grid mask.');

% These are adapter-equivalence checks: both sides use the same request and
% internal grid. The 1e-12 m/s tolerance allows only floating-point noise;
% the observed same-grid error on MATLAB R2024b is exactly zero.
sameGridTolerance_mps = 1e-12;
sameGridRelativeTolerance = 1e-12;
assert(sameFitGridRmse_mps <= sameGridTolerance_mps, ...
    'Public fit-optimized Cp RMSE differs from an equivalent direct solve.');
assert(sameFitGridMaxAbs_mps <= sameGridTolerance_mps, ...
    'Public fit-optimized maximum Cp difference differs from an equivalent direct solve.');
assert(sameFitGridMaxRel <= sameGridRelativeTolerance, ...
    'Public fit-optimized relative Cp difference differs from an equivalent direct solve.');
assert(max(abs(numericalPresetDiff_mps)) <= sameGridTolerance_mps, ...
    'Public numerical-preset Cp differs from an equivalent direct solve.');

% Viscous fitting uses the same public solver and explicit fit-optimized grid
% policy. It remains a quality/metadata check, not an equality comparison
% against an intentionally different numerical-preset grid.
viscoParams = params;
viscoParams.etaS = 0.12;
viscoOptions = lamb.fitting.mrlfe.mrlfeDefaultFitOptions(branchName, 'EtaS', viscoParams.etaS);
viscoOptions.mrlfeNumericalPreset = "fast";
viscoOptions.forwardModel = fastOptions.forwardModel;
[CpVisco_mps, rawVisco] = lamb.fitting.mrlfe.mrlfeEvaluateFitModel(viscoParams, frequency_Hz, branchName, viscoOptions);
assert(any(isfinite(CpVisco_mps)), 'Viscous mRLFE fitting evaluation produced no finite Cp points.');
assert(rawVisco.modelResult.execution.effectivePreset == "fast", ...
    'Viscous mRLFE fitting should use the public fast preset.');

fprintf('Same fit grid:    RMSE=%.6g m/s | max abs=%.6g m/s | max rel=%.6g\n', ...
    sameFitGridRmse_mps, sameFitGridMaxAbs_mps, sameFitGridMaxRel);
fprintf('Cross-grid diagnostic (no equality contract): RMSE=%.6g m/s | max abs=%.6g m/s | max rel=%.6g\n', ...
    crossPolicyRmse_mps, crossPolicyMaxAbs_mps, crossPolicyMaxRel);
fprintf('\nmRLFE fast fitting option quality test passed.\n');
end
