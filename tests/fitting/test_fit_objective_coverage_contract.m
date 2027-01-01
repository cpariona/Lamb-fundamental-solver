function test_fit_objective_coverage_contract()
%TEST_FIT_OBJECTIVE_COVERAGE_CONTRACT Protect fixed fitting-observation coverage.

fprintf('\nRunning fitting objective coverage contract test...\n');
fprintf('-----------------------------------------------\n');

experimental = struct();
experimental.frequency_Hz = [1000; 2000; 3000; 4000];
experimental.Cp_mps = [2; 3; 4; 5];
experimental.validMask = [true; true; false; true];

%% Explicitly excluded observations do not belong to the objective.
CpModel = [2.1; 3.1; NaN; 5.1];
[residuals, info] = lamb.fitting.computeDispersionFitResiduals(CpModel, experimental);
assert(max(abs(residuals - 0.1)) < 1e-12);
assert(isequal(info.objectiveMask, experimental.validMask));
assert(~info.modelFiniteMask(3));
assert(~any(info.missingModelMask));
assert(info.expectedPointCount == 3 && info.evaluatedPointCount == 3);
assert(info.coverageAccepted && info.numResiduals == 3);

%% A required model point may not disappear from the objective.
assertError(@() lamb.fitting.computeDispersionFitResiduals( ...
    [2; NaN; 4; 5], experimental), 'lamb:fitting:IncompleteModelCoverage');
assertError(@() lamb.fitting.computeDispersionFitMetrics( ...
    [2; NaN; 4; 5], experimental), 'lamb:fitting:IncompleteModelCoverage');

%% Missing coverage is an inadmissible optimizer candidate, not a better fit.
objectiveExperimental = struct('frequency_Hz', [1; 2; 3], ...
    'Cp_mps', [2; 3; 4], 'validMask', true(3,1));
problem = struct();
problem.lowerBounds = 0;
problem.upperBounds = 1;
problem.x0 = 1;
problem.residualFunction = @(x) localCoverageResidual(x, objectiveExperimental);
partialObjective = lamb.fitting.evaluateBoundedObjective(0, problem);
fullObjective = lamb.fitting.evaluateBoundedObjective(1, problem);
assert(isfinite(partialObjective) && partialObjective > 1e100, ...
    'Incomplete model coverage must receive an inadmissible objective penalty.');
assert(abs(fullObjective - 0.03) < 1e-12, ...
    'Complete model coverage must retain the ordinary SSE objective.');

%% A code error is not an inadmissible parameter and must stop the fit.
problem.residualFunction = @(x) functionThatDoesNotExist(x);
assertError(@() lamb.fitting.evaluateBoundedObjective(1, problem), ...
    'MATLAB:UndefinedFunction');

%% Every model penalizes values outside its physical domain.
domain = struct('frequency_Hz', [1000; 2000], 'Cp_mps', [2; 3], 'validMask', true(2,1));
for name = ["mu", "thickness", "rho"]
    rl = lamb.fitting.rayleigh_lamb.rlBuildFitProblem(domain, struct('freeParams', name));
    mrlfe = lamb.fitting.mrlfe.mrlfeBuildFitProblem(domain, struct('freeParams', name));
    assertPenalized(rl.objectiveFunction(-rl.x0));
    assertPenalized(mrlfe.objectiveFunction(-mrlfe.x0));
end
for name = ["mu", "thickness", "R", "k1", "IOP"]
    ae = lamb.fitting.acoustoelastic_iop_hgo.aeBuildFitProblem(domain, struct('freeParams', name));
    assertPenalized(ae.objectiveFunction(-ae.x0));
end
ae = lamb.fitting.acoustoelastic_iop_hgo.aeBuildFitProblem(domain, struct('freeParams', "thickness"));
assertPenalized(ae.objectiveFunction(realmin / 16));
assertError(@() lamb.fitting.acoustoelastic_iop_hgo.aeBuildFitProblem(domain, ...
    struct('freeParams', "mu", 'fixedParams', struct('k1', -1))), 'lamb:ae:InvalidParameters');

%% Without the atlas fallback, a missing A0 branch is penalized while the fit runs.
aeOptions = lamb.fitting.acoustoelastic_iop_hgo.aeDefaultFitOptions("Fast");
aeOptions.atlasFallbackToUnfilteredSelection = false;
aeOptions.atlasMaxStartY = 0;
ae = lamb.fitting.acoustoelastic_iop_hgo.aeBuildFitProblem(domain, ...
    struct('freeParams', "mu", 'solverOptions', aeOptions));
assertPenalized(ae.objectiveFunction(ae.x0));
assertError(@() ae.evaluateModel(ae.baseParams), 'lamb:ae:NoAdmissibleA0Branch');

%% A perturbation without an admissible solution leaves its sensitivity unavailable.
[S, sensitivityInfo] = lamb.fitting.estimateLocalSensitivity(@localInadmissibleModel, ...
    struct('a', 1), "a", struct('frequency_Hz', [1; 2; 3], 'Cp_mps', [1; 2; 3], ...
    'validMask', true(3,1)));
assert(all(isnan(S)) && ~sensitivityInfo.parameterCoverageAccepted);

%% Local sensitivity must not shrink its mask when a perturbation loses coverage.
sensitivityExperimental = struct('frequency_Hz', [1; 2; 3], ...
    'Cp_mps', [1; 2; 3], 'validMask', true(3,1));
[S, sensitivityInfo] = lamb.fitting.estimateLocalSensitivity( ...
    @localSensitivityModel, struct('a', 1), "a", sensitivityExperimental);
assert(all(isnan(S(:,1))), ...
    'Sensitivity must remain unavailable when either perturbation loses objective coverage.');
assert(~sensitivityInfo.coverageAccepted);
assert(~sensitivityInfo.parameterCoverageAccepted(1));
assert(contains(sensitivityInfo.coverageFailureReason(1), "negative:"));
assert(isequal(sensitivityInfo.objectiveMask, sensitivityExperimental.validMask));
[reusedS, reusedInfo] = lamb.fitting.estimateLocalSensitivity( ...
    @localSensitivityModel, struct('a', 1), "a", sensitivityExperimental, [], [1; 2; 3]);
assert(isequaln(reusedS, S) && isequaln(reusedInfo, sensitivityInfo), ...
    'Reusing the base prediction must preserve unavailable perturbation columns and coverage diagnostics.');
assertError(@() lamb.fitting.estimateLocalSensitivity(@localSensitivityModel, ...
    struct('a', 1), "a", sensitivityExperimental, [], [1; NaN; 3]), ...
    'lamb:fitting:IncompleteModelCoverage');

%% AE fitting rejects selected frequencies below its internal initialization anchor.
aeExperimental = struct('frequency_Hz', [100; 300; 1000], ...
    'Cp_mps', [2; 3; 4], 'validMask', true(3,1));
aeConfig = struct('freeParams', "mu", 'bounds', struct('mu', [20e3, 300e3]));
assertError(@() lamb.fitting.acoustoelastic_iop_hgo.aeBuildFitProblem( ...
    aeExperimental, aeConfig), 'lamb:fitting:AEObjectiveOutsideSupportedRange');

aeExperimental.validMask(1) = false;
aeProblem = lamb.fitting.acoustoelastic_iop_hgo.aeBuildFitProblem(aeExperimental, aeConfig);
assert(nnz(aeProblem.experimental.validMask) == 2, ...
    'Explicitly excluded AE observations below the anchor must remain excluded.');

%% The retired RL partial-coverage option cannot silently weaken the contract.
rlExperimental = struct('frequency_Hz', [1000; 2000], ...
    'Cp_mps', [2; 3], 'validMask', true(2,1));
rlConfig = struct('freeParams', "mu", ...
    'fitOptions', struct('useStandardErrorWeights', false, 'minValidFraction', 0.8));
assertError(@() lamb.fitting.rayleigh_lamb.rlBuildFitProblem( ...
    rlExperimental, rlConfig), 'lamb:fitting:UnknownName');

%% A misspelled configuration name cannot leave a default in use silently.
builders = {@lamb.fitting.rayleigh_lamb.rlBuildFitProblem, ...
    @lamb.fitting.mrlfe.mrlfeBuildFitProblem, ...
    @lamb.fitting.acoustoelastic_iop_hgo.aeBuildFitProblem};
mrlfeDefaults = lamb.fitting.mrlfe.mrlfeDefaultFitParameters();
mrlfeDefaults.etaS = 0.05;
defaults = {lamb.models.rayleigh_lamb.rlDefaultParams(), mrlfeDefaults, ...
    lamb.fitting.acoustoelastic_iop_hgo.aeDefaultFitParameters()};
for i = 1:numel(builders)
    build = builders{i};
    assertUnknownName(@() build(domain, struct('freeParms', "mu")), "fitConfig", "freeParms");
    config = struct('freeParams', "mu", 'fixedParms', struct('mu', 1));
    assertUnknownName(@() build(domain, config), "fitConfig", "fixedParms");
    for group = ["fixedParams", "initialGuess", "bounds"]
        config = struct('freeParams', "mu");
        config.(group) = struct('thikness', [1e-4, 1e-3], 'muu', [1e4, 1e5]);
        assertUnknownName(@() build(domain, config), group, ["thikness", "muu"]);
    end
    config = struct('freeParams', "mu", 'fitOptions', struct('useStandardErorWeights', true));
    assertUnknownName(@() build(domain, config), "fitOptions", "useStandardErorWeights");

    % Omitted and empty groups keep the defaults.
    omitted = build(domain, struct('freeParams', "mu"));
    empty = build(domain, struct('freeParams', "mu", 'fixedParams', [], ...
        'initialGuess', struct(), 'bounds', [], 'solverOptions', [], 'fitOptions', struct()));
    for problem = {omitted, empty}
        assert(isequal(problem{1}.baseParams, defaults{i}));
        assert(problem{1}.lowerBounds == -Inf && problem{1}.upperBounds == Inf);
        assert(isequal(problem{1}.fitOptions, struct('useStandardErrorWeights', false)));
    end
    assert(isequal(omitted.solverOptions, empty.solverOptions));

    % A bound for a valid parameter that is not free is accepted and unused.
    bounded = build(domain, struct('freeParams', "mu", ...
        'bounds', struct('mu', [2e4, 2e5], 'thickness', [1e-4, 1e-3])));
    assert(bounded.lowerBounds == 2e4 && bounded.upperBounds == 2e5);
end

%% The direct AE evaluation rejects an unknown parameter.
fitted = lamb.fitting.acoustoelastic_iop_hgo.aeDefaultFitParameters();
fitted.thikness = 1;
assertError(@() lamb.fitting.acoustoelastic_iop_hgo.aeEvaluateFitModel(fitted, 1000), ...
    'lamb:ae:UnknownParameter');

fprintf('Fitting objective coverage contract test passed.\n');
end

function assertUnknownName(fcn, group, names)
try
    fcn();
catch ME
    assert(strcmp(ME.identifier, 'lamb:fitting:UnknownName'), ...
        'Expected an unknown name error, got %s: %s', ME.identifier, ME.message);
    for text = [group, names]
        assert(contains(ME.message, text), 'The message must give %s: %s', text, ME.message);
    end
    return;
end
error('The unknown name in %s was not rejected.', group);
end

function residuals = localCoverageResidual(x, experimental)
if x < 0.5
    CpModel = [2; NaN; NaN];
else
    CpModel = [2.1; 3.1; 4.1];
end
residuals = lamb.fitting.computeDispersionFitResiduals(CpModel, experimental);
end

function CpModel = localSensitivityModel(params)
CpModel = params.a .* [1; 2; 3];
if params.a < 1
    CpModel(2) = NaN;
end
end

function CpModel = localInadmissibleModel(params)
if params.a < 1
    error('lamb:ae:NoAdmissibleA0Branch', 'No branch.');
end
CpModel = params.a .* [1; 2; 3];
end

function assertPenalized(value)
assert(isfinite(value) && value > 1e100, ...
    'Parameters without an admissible solution must receive the objective penalty.');
end

function assertError(fcn, expectedIdentifier)
try
    fcn();
catch ME
    assert(strcmp(ME.identifier, expectedIdentifier), ...
        'Expected error %s, got %s: %s', expectedIdentifier, ME.identifier, ME.message);
    return;
end
error('Expected error %s was not thrown.', expectedIdentifier);
end
