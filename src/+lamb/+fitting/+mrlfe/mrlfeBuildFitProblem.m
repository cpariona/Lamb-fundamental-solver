function problem = mrlfeBuildFitProblem(experimental, fitConfig)
%MRLFEBUILDFITPROBLEM Build an mRLFE dispersion fitting problem.
%
% Required fitConfig fields:
%   freeParams
%
% Optional fitConfig fields:
%   branchName      default "A0Like"
%   fixedParams     fields overriding mrlfeDefaultFitParameters
%   initialGuess    fields for free-parameter initial guesses
%   bounds          fields with [lower upper] bounds
%   solverOptions   mrlfeDefaultFitOptions-compatible options
%   fitOptions      residual options
%
% The viscosity parameter etaS is stored in solverOptions.mrlfeParams by the
% mRLFE solver. For fitting purposes, etaS is mirrored into baseParams so it
% can be packed/unpacked by the shared fitting helpers, then propagated back
% to solverOptions by mrlfeEvaluateFitModel.

if nargin < 2 || ~isstruct(fitConfig)
    error('fitConfig must be provided as a structure.');
end
baseParams = lamb.fitting.mrlfe.mrlfeDefaultFitParameters();
% The fluid properties are optional parameters without a default here.
lamb.fitting.validateFitConfigNames(fitConfig, [fieldnames(baseParams); ...
    {'etaS'; 'fluidDensity_kgm3'; 'fluidSoundSpeed_mps'}]);
if ~isfield(fitConfig, 'freeParams') || isempty(fitConfig.freeParams)
    error('fitConfig.freeParams is required.');
end

suppliedMask = [];
if isfield(experimental, 'validMask') && ~isempty(experimental.validMask)
    suppliedMask = logical(experimental.validMask(:));
end
experimental = lamb.fitting.validateExperimentalDispersionData(experimental, 1);
if ~isempty(suppliedMask) && ~isequal(suppliedMask, experimental.validMask)
    error('mrlfe:InvalidSelectedObservation', ...
        'Selected observations require positive finite Hz and finite Cp; validMask cannot be repaired.');
end
% Rows keep their original order, duplicates and excluded (e.g. DC) entries.
% Only admissible frequencies reach the public solver, which receives their
% unique sorted values from the evaluator.
frequency = experimental.frequency_Hz;
admissible = isfinite(frequency) & frequency > 0;
if ~all(admissible) && isempty(suppliedMask)
    error('mrlfe:InvalidSelectedObservation', ...
        'Nonpositive/nonfinite Hz require explicit validMask=false; exclusions are not inferred.');
end

branchName = lamb.fitting.getFitConfigValue(fitConfig, 'branchName', "A0Like");
branchName = string(branchName);
solverOptions = lamb.fitting.getFitConfigValue(fitConfig, 'solverOptions', ...
    lamb.fitting.mrlfe.mrlfeDefaultFitOptions(branchName, 'EtaS', 0.05));

% An option that no code reads would be saved with the fit as if it had acted.
unknown = setdiff(fieldnames(solverOptions), ...
    [fieldnames(lamb.fitting.mrlfe.mrlfeDefaultFitOptions(branchName)); {'numerics'; 'forwardModel'}]);
if ~isempty(unknown)
    error('mrlfe:UnknownSolverOption', 'Unknown mRLFE solver option: %s.', strjoin(unknown, ', '));
end
validKeys = struct('numerics', {{'preset'}}, ...
    'forwardModel', {fieldnames(lamb.fitting.mrlfe.mrlfeDefaultFitGridPolicy())});
for group = ["numerics", "forwardModel"]
    values = lamb.fitting.getFitConfigValue(solverOptions, group, struct());
    if ~isstruct(values)
        continue;
    end
    unknown = setdiff(fieldnames(values), validKeys.(group));
    if ~isempty(unknown)
        error('mrlfe:UnknownSolverOption', 'Unknown mRLFE solver option in %s: %s.', ...
            group, strjoin(unknown, ', '));
    end
end

baseParams.etaS = localEtaSFromOptions(solverOptions);
baseParams = lamb.fitting.applyParameterOverrides(baseParams, ...
    lamb.fitting.getFitConfigValue(fitConfig, 'fixedParams', struct()));
baseParams = lamb.fitting.applyParameterOverrides(baseParams, ...
    lamb.fitting.getFitConfigValue(fitConfig, 'initialGuess', struct()));

freeParams = string(fitConfig.freeParams(:));
[x0, parameterInfo] = lamb.fitting.buildParameterVector(baseParams, freeParams);

bounds = lamb.fitting.getFitConfigValue(fitConfig, 'bounds', struct());
[lowerBounds, upperBounds] = lamb.fitting.buildParameterBounds(bounds, freeParams);
lamb.models.mrlfe.configuration.mrlfeBuildSolveRequest( ...
    baseParams, unique(frequency(admissible), 'sorted'), branchName, solverOptions);
nuIndex = freeParams == "nu";
if any(lowerBounds(nuIndex) < 0.49 | upperBounds(nuIndex) >= 0.5 | ...
        ~isfinite(lowerBounds(nuIndex)) | ~isfinite(upperBounds(nuIndex)))
    error('mrlfe:UnsupportedPoissonRatio', ...
        'The public RL seed requires free nu bounds inside 0.49 <= nu < 0.5.');
end

fitOptions = lamb.fitting.getFitConfigValue(fitConfig, 'fitOptions', struct());
if ~isfield(fitOptions, 'useStandardErrorWeights')
    fitOptions.useStandardErrorWeights = false;
end

problem = struct();
problem.modelFamily = "mrlfe";
% Saved fits are reused only when this value matches. Change it whenever the
% same request would give different speeds.
problem.solverRevision = "complex-root-1";
problem.branchName = branchName;
problem.experimental = experimental;
problem.baseParams = baseParams;
problem.freeParams = freeParams;
problem.x0 = x0;
problem.lowerBounds = lowerBounds;
problem.upperBounds = upperBounds;
problem.parameterInfo = parameterInfo;
problem.solverOptions = solverOptions;
problem.fitOptions = fitOptions;
problem.optimizerOptions = struct( ...
    'fminbnd', optimset('Display', 'off', 'MaxIter', 45, ...
        'MaxFunEvals', 90, 'TolX', 1e-5), ...
    'fminsearch', optimset('Display', 'off', 'MaxIter', 60, ...
        'MaxFunEvals', 160, 'TolX', 1e-5, 'TolFun', 1e-7));
if all(admissible)
    problem.evaluateModel = @(params) lamb.fitting.mrlfe.mrlfeEvaluateFitModel(params, frequency, branchName, solverOptions);
else
    problem.evaluateModel = @(params) localEvaluateExcludedRows(params, frequency, admissible, branchName, solverOptions);
end
problem.residualFunction = @(x) localResidualFunction(x, problem);
problem.objectiveFunction = @(x) lamb.fitting.evaluateBoundedObjective(x, problem);
end

function [Cp_mps, rawResult] = localEvaluateExcludedRows(params, frequency, admissible, branchName, options)
% Explicitly excluded nonpositive/nonfinite rows are retained but not solved.
[values, rawResult] = lamb.fitting.mrlfe.mrlfeEvaluateFitModel( ...
    params, frequency(admissible), branchName, options);
Cp_mps = nan(size(frequency));
Cp_mps(admissible) = values;
available = false(size(frequency));
available(admissible) = rawResult.validMask;
rawResult.frequency_Hz = frequency;
rawResult.Cp_mps = Cp_mps;
rawResult.validMask = available;
end

function residuals = localResidualFunction(x, problem)
params = lamb.fitting.unpackParameterVector(x, problem.baseParams, problem.freeParams);
CpModel_mps = problem.evaluateModel(params);
residuals = lamb.fitting.computeDispersionFitResiduals(CpModel_mps, problem.experimental, problem.fitOptions);
end

function etaS = localEtaSFromOptions(options)
etaS = 0;
if isstruct(options) && isfield(options, 'mrlfeParams') && isfield(options.mrlfeParams, 'etaS')
    etaS = options.mrlfeParams.etaS;
end
end
