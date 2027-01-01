function result = mrlfeSolve(request)
%MRLFESOLVE Solve an mRLFE branch through the public request contract.
%   REQUEST contains branch, frequency_Hz, material, geometry, fluid,
%   numerics, selection, and fallback. Public physical fields use SI units:
%   mu_Pa, etaS_Pas, rho_kgm3, nu, thickness_m, density_kgm3, and
%   soundSpeed_mps. frequency_Hz must be positive and strictly ascending.
%   The maintained public RL seed requires 0.49 <= nu < 0.5. This is an
%   execution-support limit, not a restriction of the constitutive equations.
%
%   RESULT exposes branch, frequency_Hz, phaseVelocity_mps,
%   wavenumber_radpm, attenuation_Npm, validMask, quality, termination,
%   fallback, execution, diagnostics, and requested/effective configuration.
%   The wavenumber k is complex when etaS_Pas > 0: phaseVelocity_mps is
%   omega/real(k), wavenumber_radpm is real(k) and attenuation_Npm is -imag(k).
%   The branch starts from the Rayleigh-Lamb A0 or S0 mode and is followed by
%   continuity. If the root is lost, termination reports where, the remaining
%   points are NaN, and no other curve replaces them.
%   With a fluid much lighter than the plate, such as air, A0Like and S0Like
%   become almost equal at high frequency and can be exchanged. The speed then
%   changes by about 0.1 % or less.

configuration = lamb.models.mrlfe.configuration.mrlfeResolveConfiguration(request);
problem = lamb.models.mrlfe.core.mrlfeBuildProblem(configuration);

timerStart = tic;
seed = lamb.models.mrlfe.tracking.mrlfeBuildSeed(problem, configuration);
branchSolve = lamb.models.mrlfe.tracking.mrlfeFollowRoot(seed, problem, configuration.internalOptions.mrlfeParams);
branchSolve.seed = seed;

rawResult = lamb.models.mrlfe.results.mrlfeBuildInternalBranchResult(problem, configuration, branchSolve);
elapsedSeconds = toc(timerStart);

result = lamb.models.mrlfe.results.mrlfeBuildResult(configuration, rawResult, elapsedSeconds);
end
