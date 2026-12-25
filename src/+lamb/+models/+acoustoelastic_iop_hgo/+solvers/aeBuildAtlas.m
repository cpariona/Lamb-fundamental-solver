function [objectiveMap, yGrid, cGrid, cShear] = aeBuildAtlas(params, options)
%AEBUILDATLAS Build the AE objective landscape on the configured atlas grid.

frequency = params.frequency(:).';
cShear = sqrt(params.alpha / params.rho);
if ~all(isfinite([params.alpha, params.beta, params.gamma, cShear]))
    error('lamb:ae:NonfiniteMaterialState', ...
        'The material parameters do not give finite elastic coefficients and shear speed.');
end
yGrid = logspace(log10(options.atlasYMin), log10(options.atlasYMax), options.atlasNumYPoints);
cGrid = yGrid(:) * cShear;

cpState = cell(numel(cGrid), 1);
for j = 1:numel(cGrid)
    cpState{j} = lamb.models.acoustoelastic_iop_hgo.core.aeComputeCpState(params.alpha, params.beta, params.gamma, ...
        params.rho, params.rhoF, params.fluidBulkModulus, cGrid(j));
end

% Objective of aeObjectiveResidual on every node. The three-output pagesvd
% uses the same decomposition as that function and returns identical values.
% One frequency at a time keeps the memory independent of their number.
objectiveMap = nan(numel(cGrid), numel(frequency));
matrices = complex(zeros(5, 5, numel(cGrid)));
for k = 1:numel(frequency)
    f = frequency(k);
    for j = 1:numel(cGrid)
        matrices(:,:,j) = lamb.models.acoustoelastic_iop_hgo.core.aeBuildMatrix(params.alpha, params.beta, params.gamma, ...
            params.thickness, params.rho, params.rhoF, params.fluidBulkModulus, ...
            f, cGrid(j), options, cpState{j});
    end
    [~, singularValues, ~] = pagesvd(matrices, 'vector');
    sigmaMin = min(singularValues, [], 1);
    objectiveMap(:, k) = log10(sigmaMin);
    objectiveMap(~isfinite(sigmaMin) | sigmaMin <= 0, k) = inf;
end
end
