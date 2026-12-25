function test_fitting_helpers_smoke()
fprintf('\nRunning fitting helper smoke test...\n');
fprintf('------------------------------------\n');

experimental = struct();
experimental.frequency_Hz = [1000 2000 3000 4000];
experimental.Cp_mps = [1.0 1.5 2.0 2.5];
experimental.standardError_Cp_mps = [0.1 0.2 0.3 0.4];
experimental.validMask = [true true false true];

normalized = lamb.fitting.normalizeExperimentalDispersionData(experimental);
assert(isequal(size(normalized.frequency_Hz), [4 1]), 'frequency_Hz must be normalized to a column vector.');
assert(isequal(size(normalized.Cp_mps), [4 1]), 'Cp_mps must be normalized to a column vector.');
assert(normalized.numPoints == 4, 'Unexpected number of normalized points.');
assert(normalized.numValidPoints == 3, 'Unexpected number of valid normalized points.');

validated = lamb.fitting.validateExperimentalDispersionData(experimental, 3);
assert(validated.numValidPoints == 3, 'Validation should preserve valid point count.');

CpModel_mps = [1.1 1.4 2.2 2.7];
[residuals, residualInfo] = lamb.fitting.computeDispersionFitResiduals(CpModel_mps, experimental);
assertNumericClose(residuals, [0.1; -0.1; 0.2], 1e-12, 'Unexpected unweighted residuals.');
assert(residualInfo.numResiduals == 3, 'Unexpected number of residuals.');

weightedOptions = struct('useStandardErrorWeights', true);
[weightedResiduals, weightedInfo] = lamb.fitting.computeDispersionFitResiduals(CpModel_mps, experimental, weightedOptions);
assertNumericClose(weightedResiduals, [1.0; -0.5; 0.5], 1e-12, 'Unexpected standard-error weighted residuals.');
assert(weightedInfo.useStandardErrorWeights, 'Weighted residual info did not preserve weighting flag.');

metrics = lamb.fitting.computeDispersionFitMetrics(CpModel_mps, experimental);
assert(metrics.NumValid == 3, 'Unexpected metric valid count.');
assert(metrics.RMSE > 0 && metrics.MAE > 0, 'Metrics should report positive residual errors.');
assert(isfinite(metrics.NRMSE_MeanAbs), 'Mean-normalized RMSE should be finite.');

params = struct('mu', 50e3, 'thickness', 550e-6, 'rho', 1060);
[x, parameterInfo] = lamb.fitting.buildParameterVector(params, ["mu", "thickness"]);
assertNumericClose(x, [50e3; 550e-6], 1e-12, 'Unexpected parameter vector.');
assert(parameterInfo.numParameters == 2, 'Unexpected parameter count.');

updatedParams = lamb.fitting.unpackParameterVector([75e3; 600e-6], params, ["mu", "thickness"]);
assertNumericClose(updatedParams.mu, 75e3, 1e-12, 'mu was not unpacked correctly.');
assertNumericClose(updatedParams.thickness, 600e-6, 1e-12, 'thickness was not unpacked correctly.');
assertNumericClose(updatedParams.rho, params.rho, 1e-12, 'Fixed parameter rho should not change.');

baseParams = struct('a', 2, 'b', 0.5);
evaluateFcn = @(p) p.a + p.b .* (normalized.frequency_Hz ./ 1000);
[S, sensitivityInfo] = lamb.fitting.estimateLocalSensitivity(evaluateFcn, baseParams, ["a", "b"], normalized);
assert(isequal(size(S), [3 2]), 'Unexpected sensitivity matrix size.');
assertNumericClose(S(:, 1), ones(3, 1), 1e-6, 'Unexpected sensitivity to a.');
assertNumericClose(S(:, 2), [1; 2; 4], 1e-6, 'Unexpected sensitivity to b.');
assert(sensitivityInfo.numValidPoints == 3, 'Unexpected sensitivity valid point count.');

identifiability = lamb.fitting.assessFitIdentifiability(S, ["a", "b"]);
assert(identifiability.numParameters == 2, 'Unexpected identifiability parameter count.');
assert(identifiability.rank == 2, 'Sensitivity matrix should be full rank.');
assert(identifiability.classification == "locally_identifiable", 'Expected locally identifiable synthetic case.');

assertIdentifiabilityContract();

% Both standalone APIs and supplied predictions retain the same finite differences.
evaluations = 0;
options = struct('relativeStep', 2e-5, 'absoluteStep', 3e-8);
[referenceS, referenceInfo] = lamb.fitting.estimateLocalSensitivity( ...
    @countedModel, baseParams, ["a", "b"], normalized, options);
assert(evaluations == 5, 'Standalone sensitivity requires a base and four perturbations.');
evaluations = 0;
baseCp = evaluateFcn(baseParams);
[reusedS, reusedInfo] = lamb.fitting.estimateLocalSensitivity( ...
    @countedModel, baseParams, ["a", "b"], normalized, options, baseCp);
assert(evaluations == 4, 'A supplied base prediction must skip exactly one evaluation.');
assert(isequaln(reusedS, referenceS) && isequaln(reusedInfo, referenceInfo));
assert(isequaln(lamb.fitting.assessFitIdentifiability(reusedS, ["a", "b"]), ...
    lamb.fitting.assessFitIdentifiability(referenceS, ["a", "b"])));

fprintf('\nFitting helper smoke test passed.\n');

    function cp = countedModel(params)
        evaluations = evaluations + 1;
        cp = evaluateFcn(params);
    end
end

function assertIdentifiabilityContract()
S = [1 1; 1 2; 1 4; 1 7];
theta = [2; 0.5];
residual = [0.02; -0.01; -0.03; 0.02];
info = struct('weights', ones(4, 1), 'weightedResiduals', residual);
reference = lamb.fitting.assessFitIdentifiability(S, ["a", "b"], theta, info);
covariance = sum(residual.^2) / 2 * inv(S.' * S);
assertNumericClose(reference.relativeStandardError, sqrt(diag(covariance)) ./ theta, 1e-12, ...
    'Unexpected relative standard error.');
assert(reference.classification == "locally_identifiable" && isempty(reference.highUncertaintyParams));

% Changing the parameter units must not change the assessment.
units = [1e-6, 1e6];
scaled = lamb.fitting.assessFitIdentifiability(S ./ units, ["a", "b"], theta .* units.', info);
assert(abs(scaled.conditionNumber / reference.conditionNumber - 1) < 1e-9);
assertNumericClose(scaled.relativeStandardError, reference.relativeStandardError, 1e-9, ...
    'The relative standard error depends on the units.');
assert(scaled.rank == 2 && scaled.classification == reference.classification);

% A poorly constrained parameter is reported even when it is the only one.
insensitive = lamb.fitting.assessFitIdentifiability(1e-3 * S(:, 1), "c", 1, info);
assert(insensitive.classification == "insensitive" && insensitive.highUncertaintyParams == "c");
assert(contains(insensitive.message, "provisional indicator"));

% Weights enter the standard error, which is withheld when they leave the
% parameters numerically unresolved.
weights = [1; 2; 0.5; 4];
weighted = lamb.fitting.assessFitIdentifiability(S, ["a", "b"], theta, ...
    struct('weights', weights, 'weightedResiduals', residual));
covariance = sum(residual.^2) / 2 * inv(S.' * diag(weights.^2) * S);
assertNumericClose(weighted.relativeStandardError, sqrt(diag(covariance)) ./ theta, 1e-12, ...
    'Unexpected weighted relative standard error.');
unresolved = lamb.fitting.assessFitIdentifiability(S, ["a", "b"], theta, ...
    struct('weights', [1; 1e-20; 1e-20; 1e-20], 'weightedResiduals', residual));
assert(all(isnan(unresolved.relativeStandardError)) && isempty(unresolved.highUncertaintyParams));

% Without spare observations there is no residual variance to report.
exact = lamb.fitting.assessFitIdentifiability(S(1:2, :), ["a", "b"], theta, ...
    struct('weights', ones(2, 1), 'weightedResiduals', residual(1:2)));
assert(all(isnan(exact.relativeStandardError)) && exact.classification == "locally_identifiable");
end

function assertNumericClose(actual, expected, tol, message)
actual = actual(:);
expected = expected(:);
assert(isequal(size(actual), size(expected)), message);
assert(max(abs(actual - expected)) <= tol, message);
end
