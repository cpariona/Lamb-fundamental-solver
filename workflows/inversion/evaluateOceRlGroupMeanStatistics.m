function report = evaluateOceRlGroupMeanStatistics(assembly,rows,native,mode,fitConfig)
% Approximate 95% interval of mu in Pa for the Rayleigh-Lamb group_mean fit.
% NATIVE is the fit to the means in ASSEMBLY.groupMap; ROWS are the original
% observations. The interval describes technical repeatability at the reviewed
% thickness, density and Poisson ratio. It contains no geometry or model error.
mask=rows.validMask;
map=assembly.groupMap;
report=struct('estimator',"group_mean",'parameter',"mu_Pa",'mu_Pa',NaN, ...
    'usedRows',find(mask),'excludedRows',find(~mask),'groupCount',height(map));
precision=struct('method',"group_mean_log_speed_delta",'status',"unavailable", ...
    'reason',"",'df',NaN,'hw95',NaN);
if mode=="Pulse",precision.method="leave_one_acquisition_out_jackknife";end
if isfield(native.bestParams,'mu'),report.mu_Pa=native.bestParams.mu;end
if ~isequal(native.freeParams,"mu")
    precision.reason="mu_is_not_the_only_free_parameter";
elseif ~isRegularOptimum(native)
    precision.reason="inadmissible_optimum";
elseif mode=="QH"
    counts=cellfun(@numel,map.sourceRows);
    precision.df=sum(counts-1);
    if precision.df==0
        precision.reason="no_within_group_replication";
    else
        ss=sum(cellfun(@(r) sum((log(rows.Cp_mps(r))-mean(log(rows.Cp_mps(r)))).^2),map.sourceRows));
        C=native.Cp_exp_mps;
        % Implicit derivative of the least-squares optimum with respect to each
        % mean speed, including the curvature term of a nonzero residual.
        step=1e-3*report.mu_Pa;
        plus=predictedSpeed(native,report.mu_Pa+step);
        minus=predictedSpeed(native,report.mu_Pa-step);
        slope=(plus-minus)/(2*step);
        bend=(plus-2*native.Cp_fit_mps+minus)/step^2;
        curvature=sum(slope.^2+(native.Cp_fit_mps-C).*bend);
        if curvature>0
            precision.hw95=studentT95(precision.df)* ...
                sqrt(ss/precision.df*sum((slope/curvature.*C).^2./counts));
        end
    end
else
    acquisitions=unique(rows.sourceIndex(mask));
    n=numel(acquisitions);
    precision.df=n-1;
    deletions=nan(n,1);
    for j=1:n
        retained=mask & rows.sourceIndex~=acquisitions(j);
        if ~all(ismember(map.sourceBinIndex,assembly.lineage.sourceBinIndex(retained)))
            precision.reason="deletion_removes_group";
            continue
        end
        try
            fit=lamb.fitting.rayleigh_lamb.rlFitDispersionData( ...
                reduceOceAlphaGammaGroups(assembly,retained,@mean),fitConfig);
        catch exception
            if ~lamb.fitting.isInadmissibleParameterError(exception),rethrow(exception);end
            continue
        end
        if isRegularOptimum(fit),deletions(j)=fit.bestParams.mu;end
    end
    precision.deletionEstimates=table(acquisitions,deletions, ...
        'VariableNames',{'sourceIndex','mu_Pa'});
    if n>=2 && all(isfinite(deletions))
        precision.hw95=studentT95(n-1)*sqrt((n-1)/n*sum((deletions-mean(deletions)).^2));
    elseif precision.reason==""
        precision.reason="inadmissible_acquisition_deletion";
    end
end
if isfinite(precision.hw95)
    precision.status="available";
elseif precision.reason==""
    precision.reason="nonfinite_precision";
end
report.precision=precision;
report.interval95_Pa=report.mu_Pa+[-1 1]*precision.hw95;
end

function tf=isRegularOptimum(fit)
% A bound or an unconverged search does not give a differentiable estimate.
distance=min(fit.xBest-fit.lowerBounds,fit.upperBounds-fit.xBest);
tf=fit.optimizer.exitFlag==1 && distance>1e-6*(fit.upperBounds-fit.lowerBounds);
end

function speed=predictedSpeed(native,mu)
parameters=native.allParams;parameters.mu=mu;
speed=lamb.fitting.rayleigh_lamb.rlEvaluateFitModel(parameters,native.frequency_Hz, ...
    native.branchName,native.problem.solverOptions);
end
