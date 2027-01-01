function test_mrlfe_exact_roots()
%TEST_MRLFE_EXACT_ROOTS Compare the followed roots with independent references.
%
% References: roots of the original 5-by-5 boundary determinant, without the
% factors k/alpha and k/beta, in 60-digit arithmetic (90 digits at 10 and 334 Hz).

fprintf('\nRunning mRLFE exact root test...\n');

% A search along real k gave 6.09 m/s here and the curve fell at higher frequency.
assertRoot("A0Like", 75e3, 0.1, 1000, 0.5e-3, 15000, 7.262773766574778786, 778.4865320107107657);
assertRoot("A0Like", 75e3, 0.5, 1000, 0.5e-3, 6000, 6.423133971863407341, 539.9339116386543304);
assertRoot("S0Like", 75e3, 0.2, 1000, 0.5e-3, 8000, 13.54458420879760200, 381.3135773494711342);

% Elastic S0 is slower than the bulk shear wave here. The false root beta = 0
% stopped the old tracker at that crossing.
assertRoot("S0Like", 75e3, 0, 1000, 0.5e-3, 25000, 8.310821841663466737, 0);

assertRoot("A0Like", 75e3, 0, 1000, 0.5e-3, 1000, 3.107674790102625984, 0);
assertRoot("A0Like", 75e3, 0, 1070, 0.5e-3, 10, 0.232137807391552299, 0);
assertRoot("A0Like", 75e3, 0, 1070, 0.5e-3, 334, 1.737065389117525482, 0);

% The mode must not depend on the lowest requested frequency. Starting at
% 8000 Hz, where there are several modes, the old tracker followed another one.
assertRoot("A0Like", 20e3, 0, 1000, 1e-3, [500; 10000], 3.753276166027214801, 0);
assertRoot("A0Like", 20e3, 0, 1000, 1e-3, [8000; 10000], 3.753276166027214801, 0);

fprintf('mRLFE exact root test passed.\n');
end

function assertRoot(branch, mu_Pa, etaS_Pas, rho_kgm3, thickness_m, frequency_Hz, phaseVelocity_mps, attenuation_Npm)
% The references are for the last frequency.
request = struct('branch', branch, 'frequency_Hz', frequency_Hz);
request.material = struct('mu_Pa', mu_Pa, 'etaS_Pas', etaS_Pas, 'rho_kgm3', rho_kgm3, 'nu', 0.4999);
request.geometry = struct('thickness_m', thickness_m);
request.fluid = struct('density_kgm3', 1000, 'soundSpeed_mps', 1500);
request.numerics = struct('preset', "fast", ...
    'frequencySolveOverride_Hz', unique([0.9*frequency_Hz(1); frequency_Hz]));
result = lamb.models.mrlfe.mrlfeSolve(request);

label = sprintf('%s, mu %g Pa, etaS %g Pa*s, %g Hz', branch, mu_Pa, etaS_Pas, frequency_Hz(end));
assert(abs(result.phaseVelocity_mps(end) / phaseVelocity_mps - 1) < 1e-9, ...
    'mRLFE phase velocity differs from the exact root: %s.', label);
assert(abs(result.attenuation_Npm(end) - attenuation_Npm) <= 1e-9 * attenuation_Npm, ...
    'mRLFE attenuation differs from the exact root: %s.', label);
end
