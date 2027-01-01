function validateFitConfigNames(fitConfig, parameterNames)
%VALIDATEFITCONFIGNAMES Reject fit configuration names that no fit reads.
%
% A misspelled name would otherwise leave its default in use silently.
% parameterNames is a cell array with the parameter names of the model. The
% model-specific solverOptions are validated by each fit problem builder.

rejectUnknownNames(fitConfig, 'fitConfig', {'freeParams', 'branchName', ...
    'fixedParams', 'initialGuess', 'bounds', 'solverOptions', 'fitOptions'});
for group = ["fixedParams", "initialGuess", "bounds"]
    rejectUnknownNames(lamb.fitting.getFitConfigValue(fitConfig, group, struct()), ...
        group, parameterNames);
end
rejectUnknownNames(lamb.fitting.getFitConfigValue(fitConfig, 'fitOptions', struct()), ...
    'fitOptions', {'useStandardErrorWeights', 'optimizerOptions'});
end

function rejectUnknownNames(values, group, validNames)
if ~isstruct(values)
    return;
end
unknown = setdiff(fieldnames(values), validNames);
if ~isempty(unknown)
    error('lamb:fitting:UnknownName', 'Unknown name in %s: %s.', ...
        group, strjoin(unknown, ', '));
end
end
