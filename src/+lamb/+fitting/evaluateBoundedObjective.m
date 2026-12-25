function value = evaluateBoundedObjective(x, problem)
%EVALUATEBOUNDEDOBJECTIVE Evaluate a fit objective with bound penalties.
%
% Parameters outside the bounds, or whose model curve does not cover every
% selected observation, receive a penalty. Any other error stops the fit.

if any(x(:) < problem.lowerBounds(:)) || any(x(:) > problem.upperBounds(:))
    lowerViolation = max(problem.lowerBounds(:) - x(:), 0);
    upperViolation = max(x(:) - problem.upperBounds(:), 0);
    scale = max(abs(problem.x0(:)), 1);
    value = 1e12 * (1 + sum(((lowerViolation + upperViolation) ./ scale).^2));
    return;
end
try
    residuals = problem.residualFunction(x);
    value = sum(residuals(:).^2);
    if ~isfinite(value)
        value = realmax('double') / 1e6;
    end
catch ME
    if ~strcmp(ME.identifier, 'lamb:fitting:IncompleteModelCoverage')
        rethrow(ME);
    end
    value = realmax('double') / 1e6;
end
end
