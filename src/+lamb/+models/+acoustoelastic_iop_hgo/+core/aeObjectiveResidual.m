function objectiveValue = aeObjectiveResidual(alpha, beta, gamma, h, rho, rhoF, fluidBulkModulus, f, c, options, cpState)
%AEOBJECTIVERESIDUAL Objective for Li 2024 secular equation.
%
% The objective is log10 of the smallest singular value of the
% characteristic matrix, row-normalized only when options.normalizeRows is
% true.

if nargin < 10 || isempty(options)
    options = lamb.models.acoustoelastic_iop_hgo.aeDefaultOptions();
end
if nargin < 11
    cpState = [];
end

M = lamb.models.acoustoelastic_iop_hgo.core.aeBuildMatrix(alpha, beta, gamma, h, rho, rhoF, fluidBulkModulus, f, c, options, cpState);
[~, S, ~] = svd(M);
objectiveValue = objectiveFromSigma(min(diag(S)));
end

function value = objectiveFromSigma(sigmaMin)
if sigmaMin <= 0 || ~isfinite(sigmaMin)
    value = inf;
else
    value = log10(sigmaMin);
end
end
