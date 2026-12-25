function [params, controls] = guiResolveFitModelSetup(modelFamily, baseParams, config)
%GUIRESOLVEFITMODELSETUP Resolve physical parameters from one FitTool config.

params = guiMergeStructs(baseParams, config.fixedParams);
params = guiMergeStructs(params, config.initialGuess);
controls = config.controls;

family = guiFindFitModelFamily(modelFamily);
for i = 1:numel(family.parameters)
    meta = family.parameters(i);
    if string(meta.fixedDestination) ~= "controls"
        continue;
    end
    fieldName = char(meta.fieldName);
    if isfield(controls, fieldName) && string(meta.id) == "etaS"
        params.(fieldName) = controls.(fieldName);
    end
end
end
