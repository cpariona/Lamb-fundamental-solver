function options = mrlfeDefaultFitOptions(branchName, varargin)
%MRLFEDEFAULTFITOPTIONS Default Fast options for mRLFE fits, studies and apps.
%
% physicalTail is the only A0 policy; A0Policy rejects any other value.

p = inputParser;
addRequired(p, 'branchName', @(x)ischar(x) || isstring(x));
addParameter(p, 'EtaS', 0.05, @(x)isnumeric(x) && isscalar(x) && isfinite(x));
addParameter(p, 'A0Policy', "physicalTail", ...
    @(x)(ischar(x) || isstring(x)) && isequal(string(x), "physicalTail"));
parse(p, branchName, varargin{:});

branchName = string(p.Results.branchName);
if ~(branchName == "A0Like" || branchName == "S0Like")
    error('Unsupported mRLFE branchName "%s". Use "A0Like" or "S0Like".', branchName);
end

options = struct();
options.modelFamily = "mrlfe";
options.branchName = branchName;
options.executionProfile = "Fast";
options.effectiveExecutionProfile = "Fast";
options.robustness = "Fast";
options.mrlfeNumericalPreset = "fast";
options.mrlfeA0Policy = "physicalTail";
options.mrlfeParams = lamb.models.mrlfe.configuration.mrlfeDefaultInternalParameters();
options.mrlfeParams.etaS = p.Results.EtaS;
options.mrlfeParams.useComplexLambda = false;
end
