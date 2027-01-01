function test_mrlfe_termination_policy()
%TEST_MRLFE_TERMINATION_POLICY A lost root ends the branch and is reported.

fprintf('\nRunning mRLFE termination test...\n');

request = localRequest();
complete = lamb.models.mrlfe.mrlfeSolve(request);
assert(all(complete.validMask) && ~complete.termination.applied && ...
    complete.termination.policy == "none" && complete.termination.reason == "none", ...
    'A complete curve must not report a cut.');

% No physical case is known in which the root is lost, so the cut is imposed on
% a solved branch: first inside the grid, then at its first point.
configuration = lamb.models.mrlfe.configuration.mrlfeResolveConfiguration(request);
problem = lamb.models.mrlfe.core.mrlfeBuildProblem(configuration);
for cutIndex = [40, 2, 1]
    branch = complete.debug.solverResult.branchSolve;
    branch.cutIndex = cutIndex;
    branch.Cp(cutIndex:end) = NaN;
    branch.validCp(cutIndex:end) = false;
    branch.attenuation(cutIndex:end) = NaN;
    raw = lamb.models.mrlfe.results.mrlfeBuildInternalBranchResult(problem, configuration, branch);
    result = lamb.models.mrlfe.results.mrlfeBuildResult(configuration, raw, 0);

    termination = result.termination;
    assert(termination.applied && termination.reason == "root_lost");
    assert(termination.firstRejectedFrequency_Hz == problem.frequencySolve_Hz(cutIndex));
    assert(~any(result.validMask(termination.firstRejectedIndex:end)) && ...
        all(result.validMask(1:termination.firstRejectedIndex-1)), ...
        'The rejected index must refer to the requested frequencies.');
    assert(result.validMask(1) == (cutIndex > 1), 'A solved point must not be lost.');
    assert(isequal(isnan(result.attenuation_Npm), ~result.validMask));
    assert(all(isnan(result.phaseVelocity_mps(~result.validMask))) && ~result.fallback.applied, ...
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
request.selection = struct('strategy', "adaptive");
request.fallback = struct('policy', "none");
end
