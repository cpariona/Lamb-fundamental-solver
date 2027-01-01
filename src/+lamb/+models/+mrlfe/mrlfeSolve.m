function result = mrlfeSolve(request)
%MRLFESOLVE Solve an mRLFE branch through the public request contract.
%   REQUEST contains branch, frequency_Hz, material, geometry, fluid, and
%   numerics. Any other field is an error. Public physical fields use SI units:
%   mu_Pa, etaS_Pas, rho_kgm3, nu, thickness_m, density_kgm3, and
%   soundSpeed_mps. frequency_Hz must be positive and strictly ascending.
%   The maintained public RL seed requires 0.49 <= nu < 0.5. This is an
%   execution-support limit, not a restriction of the constitutive equations.
%
%   RESULT exposes branch, frequency_Hz, phaseVelocity_mps,
%   wavenumber_radpm, attenuation_Npm, validMask, quality, termination,
%   execution, diagnostics, and requested/effective configuration.
%   The wavenumber k is complex when etaS_Pas > 0: phaseVelocity_mps is
%   omega/real(k), wavenumber_radpm is real(k) and attenuation_Npm is -imag(k).
%   The branch starts from the Rayleigh-Lamb A0 or S0 mode and is followed by
%   continuity. If the root is lost, termination reports where, the remaining
%   points are NaN, and no other curve replaces them.
%   Limit: with a fluid much lighter than the plate, such as air, A0Like and
%   S0Like differ by less than 0.2 % once omega*thickness/cT exceeds about 18.
%   Speed and attenuation are still right within that difference, but the name
%   no longer tells which side of the plate moves.

configuration = lamb.models.mrlfe.configuration.mrlfeResolveConfiguration(request);
problem = lamb.models.mrlfe.core.mrlfeBuildProblem(configuration);

timerStart = tic;
seed = lamb.models.mrlfe.tracking.mrlfeBuildSeed(problem, configuration);
branch = lamb.models.mrlfe.tracking.mrlfeFollowRoot(seed, problem, configuration.internalOptions.mrlfeParams);
result = lamb.models.mrlfe.results.mrlfeBuildResult(configuration, problem, branch, toc(timerStart));
end
