function [objectiveMap, yGrid, cGrid, cShear] = aeBuildAtlas(params, options)
%AEBUILDATLAS Build the AE objective landscape on the configured atlas grid.

frequency = params.frequency(:).';
cShear = sqrt(params.alpha / params.rho);
yGrid = logspace(log10(options.atlasYMin), log10(options.atlasYMax), options.atlasNumYPoints);
cGrid = yGrid(:) * cShear;

cpState = cell(numel(cGrid), 1);
for j = 1:numel(cGrid)
    cpState{j} = lamb.models.acoustoelastic_iop_hgo.core.aeComputeCpState(params.alpha, params.beta, params.gamma, ...
        params.rho, params.rhoF, params.fluidBulkModulus, cGrid(j));
end

matrices = complex(zeros(5, 5, numel(cGrid), numel(frequency)));
for k = 1:numel(frequency)
    f = frequency(k);
    for j = 1:numel(cGrid)
        matrices(:,:,j,k) = lamb.models.acoustoelastic_iop_hgo.core.aeBuildMatrix(params.alpha, params.beta, params.gamma, ...
            params.thickness, params.rho, params.rhoF, params.fluidBulkModulus, ...
            f, cGrid(j), options, cpState{j});
    end
end

% Objective of aeObjectiveResidual on every page. The three-output form uses
% the same decomposition as that function and returns identical values.
[~, singularValues, ~] = pagesvd(matrices, 'vector');
sigmaMin = reshape(min(singularValues, [], 1), numel(cGrid), numel(frequency));
objectiveMap = log10(sigmaMin);
objectiveMap(~isfinite(sigmaMin) | sigmaMin <= 0) = inf;
end
