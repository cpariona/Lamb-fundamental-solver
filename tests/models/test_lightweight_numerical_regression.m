function test_lightweight_numerical_regression()
%TEST_LIGHTWEIGHT_NUMERICAL_REGRESSION Small deterministic solver snapshots.
%
% These checks are intentionally narrow: they guard stable public outputs for
% tiny cases without storing binary fixtures, writing Results/, or changing
% solver tolerances.

fprintf('Running lightweight numerical regression snapshots...\n');

%% Rayleigh-Lamb A0/S0 snapshot
rlParams = lamb.models.rayleigh_lamb.rlDefaultParams();
rlParams.fmin = 10;
rlParams.fmax = 100;
rlParams.numFrequencyPoints = 10;
rlParams.frequencySpacing = "linspace";

rlOptions = lamb.models.rayleigh_lamb.rlDefaultOptions();
rlOptions.computeA0 = true;
rlOptions.computeS0 = true;

rlResult = lamb.models.rayleigh_lamb.rlComputeFundamentalLambModes(rlParams, rlOptions);
assertNumericClose(rlResult.modes.A0.frequency_Hz([1 10]), [10; 100], 1e-12, ...
    'Rayleigh-Lamb frequency grid snapshot changed.');
assertNumericClose(rlResult.modes.A0.phaseVelocity_mps([1 5 10]), ...
    [0.469215700958464; 1.047090268270858; 1.477101928172532], 1e-12, ...
    'Rayleigh-Lamb A0 Cp snapshot changed.');
assertNumericClose(rlResult.modes.S0.phaseVelocity_mps([1 5 10]), ...
    [24.300946817086412; 24.300906235398396; 24.300779416485691], 1e-12, ...
    'Rayleigh-Lamb S0 Cp snapshot changed.');

%% mRLFE elastic snapshot
mrlfeParams = lamb.models.rayleigh_lamb.rlDefaultParams();
mrlfeParams.mu = 158e3;
mrlfeParams.rho = 1070;
mrlfeParams.nu = 0.4999;
mrlfeParams.thickness = 0.50e-3;
mrlfeParams.fmin = 500;
mrlfeParams.fmax = 4000;
mrlfeParams.numFrequencyPoints = 18;
mrlfeParams.frequencySpacing = "linspace";

requestedFrequency_Hz = linspace(500, 4000, 18).';
mrlfeA0Public = solveMRLFERegressionBranch(mrlfeParams, requestedFrequency_Hz, "A0Like");
mrlfeS0Public = solveMRLFERegressionBranch(mrlfeParams, requestedFrequency_Hz, "S0Like");

fastSolveFrequency_Hz = (500:50:4000).';
assertNumericClose(mrlfeA0Public.frequency_Hz, requestedFrequency_Hz, 1e-12, ...
    'mRLFE A0Like requested frequency grid changed.');
assertNumericClose(mrlfeS0Public.frequency_Hz, requestedFrequency_Hz, 1e-12, ...
    'mRLFE S0Like requested frequency grid changed.');
assertNumericClose(mrlfeA0Public.debug.frequencySolve_Hz, ...
    fastSolveFrequency_Hz, 1e-12, 'mRLFE A0Like fast internal grid changed.');
assertNumericClose(mrlfeS0Public.debug.frequencySolve_Hz, ...
    fastSolveFrequency_Hz, 1e-12, 'mRLFE S0Like fast internal grid changed.');
assert(mrlfeA0Public.execution.effectivePreset == "fast" && ...
    mrlfeS0Public.execution.effectivePreset == "fast", ...
    'mRLFE snapshot must use the public fast numerical preset.');
assert(~mrlfeA0Public.termination.applied && ~mrlfeS0Public.termination.applied, ...
    'mRLFE snapshot branches must be complete.');
assert(mrlfeA0Public.quality.accepted && mrlfeS0Public.quality.accepted, ...
    'mRLFE snapshot branches must retain accepted public quality.');

assert(nnz(mrlfeA0Public.validMask) == 18 && numel(mrlfeA0Public.validMask) == 18, ...
    'mRLFE A0Like valid mask snapshot changed.');
assert(nnz(mrlfeS0Public.validMask) == 18 && numel(mrlfeS0Public.validMask) == 18, ...
    'mRLFE S0Like valid mask snapshot changed.');
% Independent snapshot provenance (90/100-digit Symbolic Math Toolbox):
% solve det(M)=0 using the original five boundary conditions in mrlfeMatrix,
% independently transcribed with symbolic arithmetic. Promote the exact binary
% material coefficients and omega=2*pi*f to high precision before evaluation.
% mu=158000 Pa, rho=1070 kg/m^3, nu=.4999, full thickness=.0005 m,
% etaS=0, fluid density=1000 kg/m^3, sound speed=1500 m/s.
% Exact-frequency Cp roots at indices [1 9 18] of linspace(500,4000,18) Hz:
% A0Like: 2.564011703501224047139969, 5.384236862983095198727648,
%         7.011749326214803762122199.
% S0Like: 24.28484661735967311268978, 24.03969512719972454125429,
%         23.48159285503832922763266.
% Index 9 is an interpolated public sample, not an exact-frequency root.
% Independent roots at internal f=[2100,2150] Hz:
% A0Like: [5.329596735251024783408564, 5.387622039207143505514483];
% S0Like: [24.05024965211087584406517, 24.03902912697033356441587].
% Applying the maintained linear interpolation gives 5.384208786033254103741094
% and 24.03968915786095371111673. The expected values below are these references.
% The solver gives the roots to about 1e-13, so the absolute tolerance of
% 1e-9 m/s only allows for platform-level arithmetic.
mrlfeSnapshotTolerance_mps = 1e-9;
assertNumericClose(mrlfeA0Public.phaseVelocity_mps([1 9 18]), ...
    [2.56401170350122; 5.38420878603325; 7.01174932621380], ...
    mrlfeSnapshotTolerance_mps, ...
    'mRLFE A0Like Cp snapshot changed.');
assertNumericClose(mrlfeS0Public.phaseVelocity_mps([1 9 18]), ...
    [24.2848466173597; 24.0396891578610; 23.4815928550383], ...
    mrlfeSnapshotTolerance_mps, ...
    'mRLFE S0Like Cp snapshot changed.');

%% Acoustoelastic IOP/HGO atlasA0 snapshot
aeParams = struct();
aeParams.R = 7.8e-3;
aeParams.thickness = 550e-6;
aeParams.mu = 50e3;
aeParams.k1 = 25e3;
aeParams.k2 = 100;
aeParams.rho = 1060;
aeParams.rhoF = 1000;
aeParams.fluidBulkModulus = 2.2e9;
aeParams.frequency = logspace(log10(300), log10(15e3), 35);
aeParams.IOP = 15 * 133.322;

aeOptions = lamb.models.acoustoelastic_iop_hgo.aeDefaultOptions();
aeOptions.atlasNumYPoints = 300;
aeOptions.atlasTopNMinima = 12;
aeOptions.atlasBranchPolicy = "atlasA0";

aeResult = lamb.models.acoustoelastic_iop_hgo.aeSolveBranch(aeParams, aeOptions);
assert(nnz(aeResult.validMask) == 35 && numel(aeResult.validMask) == 35, ...
    'AE IOP/HGO validMask snapshot changed.');
assert(string(aeResult.quality.policyName) == "atlasA0", ...
    'AE IOP/HGO policy snapshot changed.');
% Independent provenance: the cosh/sinh determinant A17 of Li et al. 2024 with
% the element (5,4) corrected, evaluated in 250-digit arithmetic, has its A0
% roots at 2.455677151763336, 4.939957931673697 and 6.728343210856783 m/s. The
% production values are within 6e-9 of them in relative terms. The previous
% snapshot, from the unscaled basis, was within 1.8e-7.
assertNumericClose(aeResult.phaseVelocity_mps([1 18 35]), ...
    [2.455677155838596; 4.939957950084748; 6.728343248996545], 1e-12, ...
    'AE IOP/HGO atlasA0 Cp snapshot changed.');

fprintf('test_lightweight_numerical_regression passed. Solver snapshots are unchanged.\n');
end

function result = solveMRLFERegressionBranch(params, frequency_Hz, branchName)
options = lamb.models.mrlfe.mrlfeDefaultOptions();
options.mrlfeParams = lamb.models.mrlfe.configuration.mrlfeDefaultInternalParameters();
options.mrlfeParams.etaS = 0;
request = lamb.models.mrlfe.configuration.mrlfeBuildSolveRequest(params, frequency_Hz, branchName, options);
result = lamb.models.mrlfe.mrlfeSolve(request);
end

function assertNumericClose(actual, expected, tol, message)
assert(numel(actual) == numel(expected), message);
actual = actual(:);
expected = expected(:);
assert(all(isfinite(actual) == isfinite(expected)), message);
assert(max(abs(actual(:) - expected(:))) <= tol, message);
end
