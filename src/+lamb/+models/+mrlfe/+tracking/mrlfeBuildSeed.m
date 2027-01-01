function [seed, seedResult] = mrlfeBuildSeed(problem, configuration)
%MRLFEBUILDSEED Rayleigh-Lamb root from which the mRLFE mode is followed.
%
% The seed is the A0 or S0 root of the same plate without fluid or viscosity at
% omega*thickness/cT = 0.2. There the plate is thin compared with the
% wavelength, so A0 and S0 are far apart and there is no other propagating mode.
% The seed frequency depends only on the plate, so that the requested
% frequencies cannot change which mode is followed.

frequency_Hz = 0.2 * problem.material.CT / problem.geometry.thickness / (2*pi);
params = problem.params;
params.frequencyVector_Hz = frequency_Hz * [1; 1.1]; % The public API needs two.
params.frequencySpacing = "explicit";
params.fmin = params.frequencyVector_Hz(1);
params.fmax = params.frequencyVector_Hz(2);
params.numFrequencyPoints = 2;

modeName = char(erase(configuration.branch, "Like"));
options = lamb.models.rayleigh_lamb.rlDefaultOptions("Fast");
options.computeA0 = modeName == "A0";
options.computeS0 = modeName == "S0";
seedResult = lamb.models.rayleigh_lamb.rlComputeFundamentalLambModes(params, options);
mode = seedResult.modes.(modeName);

seed = struct();
seed.family = configuration.branch;
seed.frequency = frequency_Hz;
seed.omega = 2*pi*frequency_Hz;
seed.Cp = mode.phaseVelocity_mps(1);
seed.k = mode.wavenumber_radpm(1);
seed.valid = mode.validMask(1);
end
