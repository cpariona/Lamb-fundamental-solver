function summary = assessFitIdentifiability(S, freeParams, parameterValues, residualInfo)
%ASSESSFITIDENTIFIABILITY Assess local identifiability from a sensitivity matrix.
%
% S has one row per valid experimental point and one column per free
% parameter. The helper reports rank, condition number, sensitivity-column
% correlations, and a coarse classification. Rank and condition number use
% columns scaled to unit norm, so they do not depend on the parameter units.
%
% Optional parameterValues (fitted values) and residualInfo (second output of
% computeDispersionFitResiduals) add relativeStandardError, the linearized
% standard error of each parameter over its absolute value. It assumes
% independent residuals with the variance observed in the fit. It is NaN when
% the inputs, the rank or the degrees of freedom do not support it.
% highUncertaintyParams lists the parameters above relativeUncertaintyThreshold.
% That threshold is a provisional indicator: it turns "locally_identifiable"
% into "insensitive" and never rejects a fit.

if nargin < 1 || ~isnumeric(S) || isempty(S)
    error('S must be a nonempty numeric sensitivity matrix.');
end
if nargin < 2 || isempty(freeParams)
    freeParams = "theta" + string(1:size(S, 2));
end

freeParams = string(freeParams(:));
if numel(freeParams) ~= size(S, 2)
    error('freeParams must have one name per sensitivity column.');
end

finiteRows = all(isfinite(S), 2);
Sfinite = S(finiteRows, :);
Sscaled = localUnitColumns(Sfinite);

summary = struct();
summary.freeParams = freeParams;
summary.numValidRows = size(Sfinite, 1);
summary.numParameters = size(S, 2);
summary.numFiniteRows = nnz(finiteRows);
summary.rank = rank(Sscaled);
summary.relativeStandardError = NaN(size(S, 2), 1);
summary.relativeUncertaintyThreshold = 0.5;
summary.highUncertaintyParams = strings(0, 1);

if isempty(Sfinite) || size(Sfinite, 1) < 1
    summary.conditionNumber = Inf;
    summary.correlationMatrix = NaN(size(S, 2));
    summary.maxAbsOffDiagonalCorrelation = NaN;
    summary.classification = "insufficient_data";
    summary.message = "No finite sensitivity rows are available.";
    return;
end

summary.conditionNumber = cond(Sscaled.' * Sscaled);
summary.correlationMatrix = localColumnCorrelation(Sfinite);
summary.maxAbsOffDiagonalCorrelation = localMaxAbsOffDiagonal(summary.correlationMatrix);
if nargin >= 4 && summary.numValidRows > summary.numParameters
    summary.relativeStandardError = localRelativeStandardError(Sfinite, parameterValues, ...
        residualInfo.weights(finiteRows), residualInfo.weightedResiduals(finiteRows));
    summary.highUncertaintyParams = freeParams( ...
        summary.relativeStandardError > summary.relativeUncertaintyThreshold);
end

if summary.numValidRows < summary.numParameters
    summary.classification = "underdetermined";
    summary.message = "Fewer valid data points than free parameters.";
elseif summary.rank < summary.numParameters
    summary.classification = "rank_deficient";
    summary.message = "Sensitivity matrix is rank deficient.";
elseif summary.conditionNumber > 1e6
    summary.classification = "ill_conditioned";
    summary.message = "Sensitivity normal matrix is ill-conditioned.";
elseif summary.conditionNumber > 1e4 || summary.maxAbsOffDiagonalCorrelation > 0.95
    summary.classification = "weakly_identifiable";
    summary.message = "Fit is potentially weakly identifiable.";
elseif ~isempty(summary.highUncertaintyParams)
    summary.classification = "insensitive";
    summary.message = "The data constrain at least one parameter poorly.";
else
    summary.classification = "locally_identifiable";
    summary.message = "Local sensitivity suggests the selected parameters are identifiable.";
end
if ~isempty(summary.highUncertaintyParams)
    summary.message = summary.message + sprintf( ...
        " Relative standard error above %.0f%% (provisional indicator): %s.", ...
        100 * summary.relativeUncertaintyThreshold, strjoin(summary.highUncertaintyParams, ", "));
end
end

function [scaled, columnNorm] = localUnitColumns(S)
columnNorm = vecnorm(S, 2, 1);
columnNorm(columnNorm == 0) = 1;
scaled = S ./ columnNorm;
end

function value = localRelativeStandardError(S, parameterValues, weights, weightedResiduals)
[scaled, columnNorm] = localUnitColumns(S .* weights);
if rank(scaled) < size(S, 2)
    value = NaN(size(S, 2), 1);
    return;
end
[~, R] = qr(scaled, 0);
variance = sum(weightedResiduals.^2) / (size(S, 1) - size(S, 2));
standardError = sqrt(variance * sum(inv(R).^2, 2)) ./ columnNorm(:);
value = standardError ./ abs(parameterValues(:));
end

function C = localColumnCorrelation(S)
numParameters = size(S, 2);
C = eye(numParameters);
if numParameters == 1
    return;
end

for i = 1:numParameters
    for j = i+1:numParameters
        si = S(:, i);
        sj = S(:, j);
        si = si - mean(si);
        sj = sj - mean(sj);
        denom = sqrt(sum(si.^2) * sum(sj.^2));
        if denom > 0
            value = sum(si .* sj) / denom;
        else
            value = NaN;
        end
        C(i, j) = value;
        C(j, i) = value;
    end
end
end

function value = localMaxAbsOffDiagonal(C)
if size(C, 1) <= 1
    value = 0;
    return;
end
mask = ~eye(size(C));
values = abs(C(mask));
values = values(isfinite(values));
if isempty(values)
    value = NaN;
else
    value = max(values);
end
end
