function test_mrlfe_solve_request_builder()
%TEST_MRLFE_SOLVE_REQUEST_BUILDER Validate canonical mRLFE request translation.

fprintf('\nRunning model-owned mRLFE solve-request builder test...\n');
fprintf('------------------------------------------------------\n');

root = testRepositoryRoot(mfilename('fullpath'));
expectedOwner = fullfile(root, 'src', '+lamb', '+models', '+mrlfe', '+configuration', 'mrlfeBuildSolveRequest.m');
assert(strcmp(which('lamb.models.mrlfe.configuration.mrlfeBuildSolveRequest'), expectedOwner), ...
    'lamb.models.mrlfe.configuration.mrlfeBuildSolveRequest must resolve to the model configuration owner.');

frequency_Hz = [1000; 2000; 4000];
params = struct('mu', 81e3, 'etaS', 0.07, 'rho', 1060, 'nu', 0.495, ...
    'thickness', 0.62e-3, 'fluidDensity', 998, 'fluidSoundSpeed', 1480);
options = struct('mrlfeNumericalPreset', "balanced", ...
    'mrlfeParams', struct('etaS', 0.09, 'fluidDensity', 1010, 'fluidSoundSpeed', 1510));
a0 = lamb.models.mrlfe.configuration.mrlfeBuildSolveRequest(params, frequency_Hz, "A0Like", options);
assertRequest(a0, "A0Like", "balanced", 0.07);
assert(a0.material.mu_Pa == params.mu && a0.material.rho_kgm3 == params.rho);
assert(a0.material.nu == params.nu && a0.geometry.thickness_m == params.thickness);
assert(a0.fluid.density_kgm3 == params.fluidDensity);
assert(a0.fluid.soundSpeed_mps == params.fluidSoundSpeed);

s0 = lamb.models.mrlfe.configuration.mrlfeBuildSolveRequest(rmfield(params, 'etaS'), frequency_Hz, "S0Like", options);
assertRequest(s0, "S0Like", "balanced", 0.09);

canonical = struct('mu_Pa', 82e3, 'etaS_Pas', 0, 'rho_kgm3', 1070, 'nu', 0.49, ...
    'thickness_m', 0.55e-3, 'fluidDensity_kgm3', 997, 'fluidSoundSpeed_mps', 1492);
canonicalRequest = lamb.models.mrlfe.configuration.mrlfeBuildSolveRequest(canonical, frequency_Hz, "A0Like", struct());
assertRequest(canonicalRequest, "A0Like", "fast", 0);
assert(canonicalRequest.fluid.density_kgm3 == canonical.fluidDensity_kgm3);
assert(canonicalRequest.fluid.soundSpeed_mps == canonical.fluidSoundSpeed_mps);

numericsOptions = options;
numericsOptions.numerics = struct('preset', "robust");
robust = lamb.models.mrlfe.configuration.mrlfeBuildSolveRequest(params, frequency_Hz, "A0Like", numericsOptions);
assert(robust.numerics.preset == "robust", ...
    'Explicit numerics.preset must take precedence over mrlfeNumericalPreset.');

assertErrorId(@() lamb.models.mrlfe.configuration.mrlfeBuildSolveRequest(params, frequency_Hz, "B1", options), 'mrlfe:InvalidBranch');
assertErrorId(@() lamb.models.mrlfe.configuration.mrlfeBuildSolveRequest(params, [1000; 900], "A0Like", options), 'mrlfe:InvalidFrequencyOrder');
assertErrorId(@() lamb.models.mrlfe.configuration.mrlfeBuildSolveRequest(setfield(params, 'mu', 0), frequency_Hz, "A0Like", options), 'mrlfe:InvalidMaterial'); %#ok<SFLD>
assertErrorId(@() lamb.models.mrlfe.configuration.mrlfeBuildSolveRequest(params, frequency_Hz, "A0Like", struct('mrlfeNumericalPreset', "unsupported")), 'mrlfe:InvalidNumericalPreset');

assertErrorId(@() lamb.models.mrlfe.configuration.mrlfeBuildSolveRequest(params, frequency_Hz, "A0Like", ...
    struct('mrlfeParams', struct('useComplexLambda', true))), 'mrlfe:UnknownRequestField');

fprintf('Model-owned mRLFE solve-request builder test passed.\n');
end

function assertRequest(request, branch, preset, etaS)
assert(request.branch == branch);
assert(request.numerics.preset == preset);
assert(request.material.etaS_Pas == etaS);
end

function assertErrorId(fcn, expectedId)
try
    fcn();
catch err
    assert(strcmp(err.identifier, expectedId), ...
        'Expected error "%s", got "%s".', expectedId, err.identifier);
    return;
end
error('Expected error "%s" was not thrown.', expectedId);
end
