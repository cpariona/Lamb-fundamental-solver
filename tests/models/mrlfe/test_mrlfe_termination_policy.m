function test_mrlfe_termination_policy()
%TEST_MRLFE_TERMINATION_POLICY Validate maintained termination behavior.

fprintf('\nRunning mRLFE termination policy test...\n');
fprintf('---------------------------------------\n');

physicalTail = lamb.models.mrlfe.mrlfeSolve(localRequest("A0Like", 0.05, "physicalTail"));
none = lamb.models.mrlfe.mrlfeSolve(localRequest("A0Like", 0.05, "none"));
s0PhysicalTail = lamb.models.mrlfe.mrlfeSolve(localRequest("S0Like", 0.05, "physicalTail"));

assert(isfield(physicalTail.debug.solverResult.branchSolve, 'physicalCorridor'), ...
    'A0 physicalTail should evaluate the physical-tail policy.');
assert(~isfield(none.debug.solverResult.branchSolve, 'physicalCorridor'), ...
    'A0 none policy must not apply the physical-tail policy.');
assert(~isfield(s0PhysicalTail.debug.solverResult.branchSolve, 'physicalCorridor'), ...
    'S0 must not apply A0 physical-tail policy.');
assert(none.termination.policy == "none", 'Termination metadata should preserve requested none policy.');
assert(none.fallback.applied == false, 'Termination policy must not apply fallback.');
assert(~physicalTail.termination.applied && isempty(physicalTail.termination.cuts), ...
    'A complete curve must not report a cut.');
assertReportedCuts();

fprintf('mRLFE termination policy test passed.\n');
end

function assertReportedCuts()
% The tracker cut alone, and a physical-tail cut that precedes a tracker cut.
request = localRequest("A0Like", 0.3, "physicalTail");
request.frequency_Hz = linspace(300, 3000, 25).';
request.material.mu_Pa = 8e3;
request.geometry.thickness_m = 2e-3;
adaptiveOnly = lamb.models.mrlfe.mrlfeSolve(request);
request.material.mu_Pa = 3e3;
request.material.etaS_Pas = 0.02;
both = lamb.models.mrlfe.mrlfeSolve(request);

assert(isequal([adaptiveOnly.termination.cuts.policy], "adaptiveContinuationCut"));
assert(isequal([both.termination.cuts.policy], ...
    ["guideRatioConditionalTailCut", "adaptiveContinuationCut"]));
for result = [adaptiveOnly, both]
    termination = result.termination;
    lastValid = find(result.validMask, 1, 'last');
    assert(termination.applied && termination.reason == termination.cuts(1).reason);
    assert(termination.firstRejectedIndex == lastValid + 1, ...
        'The rejected index must refer to the requested frequencies.');
    assert(termination.firstRejectedFrequency_Hz > result.frequency_Hz(lastValid));
end

% A gap just before the physical-tail cut moves the first rejected request.
configuration = lamb.models.mrlfe.configuration.mrlfeResolveConfiguration(request);
problem = lamb.models.mrlfe.core.mrlfeBuildProblem(configuration);
branch = both.debug.solverResult.branchSolve;
gap = branch.physicalCorridor.FirstCutIndex + (-6:-1);
branch.Cp(gap) = NaN;
branch.validCp(gap) = false;
raw = lamb.models.mrlfe.results.mrlfeBuildInternalBranchResult(problem, configuration, branch, "test", "test");
gapped = lamb.models.mrlfe.results.mrlfeBuildResult(configuration, raw, 0);
assert(gapped.termination.firstRejectedIndex == find(gapped.validMask, 1, 'last') + 1);
assert(gapped.termination.firstRejectedIndex < both.termination.firstRejectedIndex);
end

function request = localRequest(branch, etaS, terminationPolicy)
request = struct();
request.branch = string(branch);
request.frequency_Hz = linspace(1000, 6000, 10).';
request.material = struct('mu_Pa', 75e3, 'etaS_Pas', etaS, 'rho_kgm3', 1000, 'nu', 0.4999);
request.geometry = struct('thickness_m', 0.5e-3);
request.fluid = struct('density_kgm3', 1000, 'soundSpeed_mps', 1500);
request.numerics = struct('preset', "fast");
request.selection = struct('strategy', "adaptive");
request.termination = struct('policy', string(terminationPolicy));
request.fallback = struct('policy', "none");
end
