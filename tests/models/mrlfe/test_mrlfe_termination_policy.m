function test_mrlfe_termination_policy()
%TEST_MRLFE_TERMINATION_POLICY A lost root ends the branch and is reported.

fprintf('\nRunning mRLFE termination test...\n');

request = localRequest();
complete = lamb.models.mrlfe.mrlfeSolve(request);
assert(all(complete.validMask) && ~complete.termination.applied && ...
    complete.termination.reason == "none", ...
    'A complete curve must not report a cut.');

% A fluid slower than the plate wave has no bound S0 mode, so nothing is solved.
slowFluid = request;
slowFluid.branch = "S0Like";
slowFluid.fluid.soundSpeed_mps = 16;
lost = lamb.models.mrlfe.mrlfeSolve(slowFluid);
assert(lost.termination.applied && ~any(lost.validMask) && ...
    all(isnan(lost.phaseVelocity_mps)) && all(isnan(lost.attenuation_Npm)), ...
    'A lost root must not publish speed or attenuation.');

% No case is known in which the root is lost later, so the cut is imposed on a
% solved branch: first inside the grid, then at its first point.
configuration = lamb.models.mrlfe.configuration.mrlfeResolveConfiguration(request);
problem = lamb.models.mrlfe.core.mrlfeBuildProblem(configuration);
for cutIndex = [40, 2, 1]
    branch = complete.debug.branchSolve;
    branch.cutIndex = cutIndex;
    branch.Cp(cutIndex:end) = NaN;
    branch.attenuation(cutIndex:end) = NaN;
    result = lamb.models.mrlfe.results.mrlfeBuildResult(configuration, problem, branch, 0);

    termination = result.termination;
    assert(termination.applied && termination.reason == "root_lost");
    assert(termination.firstRejectedFrequency_Hz == problem.frequencySolve_Hz(cutIndex));
    assert(~any(result.validMask(termination.firstRejectedIndex:end)) && ...
        all(result.validMask(1:termination.firstRejectedIndex-1)), ...
        'The rejected index must refer to the requested frequencies.');
    assert(result.validMask(1) == (cutIndex > 1), 'A solved point must not be lost.');
    assert(isequal(isnan(result.attenuation_Npm), ~result.validMask));
    assert(all(isnan(result.phaseVelocity_mps(~result.validMask))), ...
        'A lost root must not be replaced.');
end

fprintf('mRLFE termination test passed.\n');
end

function request = localRequest()
request = struct();
request.branch = "A0Like";
request.frequency_Hz = linspace(1000, 6000, 10).';
request.material = struct('mu_Pa', 75e3, 'etaS_Pas', 0.05, 'rho_kgm3', 1000, 'nu', 0.4999);
request.geometry = struct('thickness_m', 0.5e-3);
request.fluid = struct('density_kgm3', 1000, 'soundSpeed_mps', 1500);
request.numerics = struct('preset', "fast");
end
