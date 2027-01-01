function [Cp_mps, rawResult] = mrlfeEvaluateFitModel(params, frequency_Hz, branchName, solverOptions)
%MRLFEEVALUATEFITMODEL Evaluate mRLFE Cp on a fitting frequency grid.
%
% Repeated optimizer evaluations use forwardModel.gridPolicy = "fitOptimized"
% by default. Explicit requested-curve evaluations set the policy to
% "numericalPreset" and therefore use the selected Fast/Balanced/Robust grid.

if nargin < 3 || isempty(branchName)
    branchName = "A0Like";
end
if nargin < 4 || isempty(solverOptions)
    solverOptions = lamb.fitting.mrlfe.mrlfeDefaultFitOptions(branchName, 'EtaS', 0.05);
end

branchName = string(branchName);
frequencyInput = frequency_Hz(:);
if isempty(frequencyInput) || any(~isfinite(frequencyInput)) || any(frequencyInput <= 0)
    error('frequency_Hz must contain positive finite values.');
end

% The public solver needs a strictly ascending axis. Joint repetitions may
% repeat or interleave frequencies, so solve each distinct frequency once and
% map the prediction back to every requested row (no averaging, no row loss).
frequencySolveInput = unique(frequencyInput, 'sorted');
[~, rowIndex] = ismember(frequencyInput, frequencySolveInput);

request = lamb.models.mrlfe.configuration.mrlfeBuildSolveRequest(params, frequencySolveInput, branchName, solverOptions);
[request, fitGridMetadata] = applyForwardGridPolicy(request, frequencySolveInput, solverOptions);
modelResult = lamb.models.mrlfe.mrlfeSolve(request);
Cp_mps = modelResult.phaseVelocity_mps(rowIndex);

% Only the observation-aligned arrays are expanded. modelResult, fitGrid and
% frequencySolve_Hz describe the solve over the distinct frequencies.
rawResult = struct();
rawResult.modelFamily = "mrlfe";
rawResult.modelName = "mRLFE";
rawResult.branchName = modelResult.branch;
rawResult.frequency_Hz = frequencyInput;
rawResult.Cp_mps = Cp_mps;
rawResult.validMask = modelResult.validMask(rowIndex);
rawResult.params = params;
rawResult.options = solverOptions;
rawResult.modelResult = modelResult;
rawResult.frequencySolve_Hz = modelResult.debug.frequencySolve_Hz;
rawResult.fitGrid = fitGridMetadata;
end

function [request, metadata] = applyForwardGridPolicy(request, frequencyInput, options)
forwardModel = struct();
if isstruct(options) && isfield(options, 'forwardModel') && isstruct(options.forwardModel)
    forwardModel = options.forwardModel;
end
policy = string(getStructField(forwardModel, 'gridPolicy', "fitOptimized"));
metadata = struct('gridPolicy', policy);

switch policy
    case "fitOptimized"
        [frequencySolve_Hz, metadata] = lamb.fitting.mrlfe.mrlfeBuildFitFrequencyGrid(frequencyInput, forwardModel);
        request.numerics.frequencySolveOverride_Hz = frequencySolve_Hz;
    case "numericalPreset"
        % No override: the production solver resolves the selected preset.
    otherwise
        error('mrlfe:InvalidFitGridPolicy', ...
            'Unsupported mRLFE forwardModel.gridPolicy "%s". Use "fitOptimized" or "numericalPreset".', policy);
end
end

function value = getStructField(s, fieldName, defaultValue)
value = defaultValue;
if isstruct(s) && isfield(s, fieldName) && ~isempty(s.(fieldName))
    value = s.(fieldName);
end
end
