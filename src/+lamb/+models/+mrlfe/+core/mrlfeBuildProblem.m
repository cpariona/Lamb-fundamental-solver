function problem = mrlfeBuildProblem(configuration)
%MRLFEBUILDPROBLEM Build the internal model-layer problem for mRLFE solving.

frequencyInput = configuration.request.frequency_Hz(:);
[frequencySolve_Hz, frequencyGrid] = lamb.models.mrlfe.core.mrlfeResolveSolveFrequencyGrid( ...
    frequencyInput, configuration.request.numerics, configuration.numericalPreset);
params = configuration.solverParams;

problem = struct();
problem.frequencyRequested_Hz = frequencyInput;
problem.frequencySolve_Hz = frequencySolve_Hz;
problem.frequencyGrid = frequencyGrid;
problem.params = params;
problem.material = lamb.elasticity.elasticFromMuNu(params.mu, params.nu, params.rho);
problem.geometry = struct('thickness', params.thickness);
end
