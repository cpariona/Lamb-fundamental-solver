function tf = isRegularRlOptimum(fit)
% True for a converged Rayleigh-Lamb optimum inside its bounds. A bound or an
% unconverged search is neither a differentiable estimate nor a least-squares fit.
options=fit.problem.optimizerOptions.(fit.optimizer.name);
if isfield(fit.problem.fitOptions,'optimizerOptions') && ...
        ~isempty(fit.problem.fitOptions.optimizerOptions)
    options=fit.problem.fitOptions.optimizerOptions;
end
% The optimizer can stop this far from a bound it has converged to: about 2/3 of
% TolX with fminbnd and 2 TolX with fminsearch.
tolX=optimget(options,'TolX',1e-4);
if fit.optimizer.name=="fminbnd",tolX=tolX/3;end
stopping=2*(sqrt(eps)*abs(fit.xBest)+tolX);
range=fit.upperBounds-fit.lowerBounds;
range(isinf(range))=0; % An infinite range gives no scale for the distance.
distance=min(fit.xBest-fit.lowerBounds,fit.upperBounds-fit.xBest);
tf=fit.optimizer.exitFlag==1 && all(distance>max(1e-6*range,stopping));
end
