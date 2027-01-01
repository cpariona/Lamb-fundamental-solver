function report = evaluateOceAlphaGammaStatistics(assembly,rows,native,mode,review,reduction)
% Evaluate technical repeatability of the pooled group-mean estimate in Pa.
% Original rows, physical inputs, native options and acceptance are read-only.
% Alpha and gamma are mathematical fit results; neither is individually
% established as a reliable biomechanical quantity by this evaluation.
mask=rows.validMask;
alert=rows.alertConsensusDeviation | rows.alertDiagnosticNotEvaluable | rows.alertRobustTrigger;
physical=native.physical;
options=native.options;
if reduction=="group_mean"
    pooled=native;
    map=assembly.groupMap;
else
    [pooled,map,unavailableReason]=representativeFit(mask,@mean);
end
report=struct('estimator',"group_mean",'theta_Pa',theta(pooled), ...
    'usedRows',find(mask),'excludedRows',find(~mask),'alertedRows',find(alert & mask));
if isempty(pooled)
    x=[];
    if mode=="QH",groups=assembly.physicalFrequency_Hz;else,groups=assembly.lineage.sourceBinIndex;end
    G=numel(unique(groups(mask)));
else
    x=pooled.etaSquared;
    G=numel(x);
end
report.groupCount=G;
report.etaSquaredWindow=[NaN NaN];
report.E_ext=NaN;
if ~isempty(x)
    report.etaSquaredWindow=[min(x) max(x)];
    if std(x,1)>0,report.E_ext=(1-mean(x))/std(x,1);end
end
precision=struct('method',"",'status',"unavailable",'reason',"", ...
    'df',NaN,'hw95',NaN);
if mode=="QH"
    precision.method="pooled_log_speed_delta";
else
    precision.method="leave_one_acquisition_out_jackknife";
end
if isempty(pooled)
    precision.reason=unavailableReason;
elseif G<=2
    precision.reason="insufficient_groups_for_precision";
elseif pooled.diagnostics.designRank<2
    precision.reason="rank_deficient";
elseif mode=="QH"
    counts=cellfun(@numel,map.sourceRows);
    precision.df=sum(counts-1);
    if precision.df==0
        precision.reason="no_within_group_replication";
    else
        ss=sum(cellfun(@(r) sum((log(rows.Cp_mps(r))-mean(log(rows.Cp_mps(r)))).^2),map.sourceRows));
        C=pooled.experimental.Cp_mps;
        q=pi*pooled.experimental.frequency_Hz*physical.thickness_m./C;
        % Differentiate the public master curve at the assessment's relative
        % numerical step, then propagate changes in BOTH sides of the native OLS.
        step=1e-6*q;
        curve=@lamb.models.acoustoelastic_alpha_gamma.aeAlphaGammaA0MasterCurve;
        xq=(curve(q+step).etaSquared-curve(q-step).etaSquared)./(2*step);
        X=[ones(G,1),-x];
        weights=(X'*X)\[1;-1];
        leverage=X*weights;
        residual=-pooled.regressionResidual_Pa;
        gradient=leverage.*(2*physical.density_kgpm3*C) + ...
            (leverage*pooled.gamma_Pa-weights(2)*residual).*(-xq.*q./C);
        se=sqrt(ss/precision.df*sum((gradient.*C).^2./counts));
        precision.hw95=t95(precision.df)*se;
    end
else
    acquisitions=unique(rows.sourceIndex(mask));
    n=numel(acquisitions);
    precision.df=n-1;
    deletions=nan(n,1);
    signOnly=false(n,1);
    for j=1:n
        retained=mask & rows.sourceIndex~=acquisitions(j);
        if ~all(ismember(map.sourceBinIndex,assembly.lineage.sourceBinIndex(retained)))
            precision.reason="deletion_removes_group";
            continue
        end
        fit=representativeFit(retained,@mean);
        % Repeatability describes the unconstrained estimator. A deletion
        % rejected ONLY by the tensile-sign rule keeps its candidate (native
        % admissibility is reported separately); any other rejection does not.
        signOnly(j)=isSignOnly(fit);
        if ~isempty(fit) && (fit.accepted || signOnly(j)),deletions(j)=theta(fit);end
    end
    precision.deletionEstimates=table(acquisitions,deletions,signOnly, ...
        'VariableNames',{'sourceIndex','theta_Pa','signOnlyRejected'});
    if n>=2 && all(isfinite(deletions))
        precision.hw95=t95(n-1)*sqrt((n-1)/n*sum((deletions-mean(deletions)).^2));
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
report.interval95_Pa=report.theta_Pa+[-1 1]*precision.hw95;
report.signLimited=isfinite(precision.hw95) && isSignOnly(pooled) && abs(report.theta_Pa)<=precision.hw95;

report.includeResolutionExcluded=sensitivity(rows.resolutionRelaxedMask);
report.removeAlerted=sensitivity(mask & ~alert);
med=representativeFit(mask,@median);
joint=native;
if reduction=="group_mean"
    if mode=="QH"
        outcome=fitOceQhAlphaGamma(assembly,physical,review,options);
        joint=outcome.nativeResult;
    else
        joint=lamb.fitting.acoustoelastic_alpha_gamma.aeAlphaGammaFitDispersion( ...
            assembly.experimental,physical,options);
    end
end
estimates=[theta(pooled);theta(med);theta(joint)];
report.routes=table(["group_mean";"group_median";"native_rows"],estimates, ...
    [~isempty(pooled) && pooled.accepted; ~isempty(med) && med.accepted; joint.accepted], ...
    'VariableNames',{'route','theta_Pa','accepted'});
report.routeSpread_Pa=NaN;
if all(isfinite(estimates)),report.routeSpread_Pa=max(estimates)-min(estimates);end
if precision.status=="unavailable"
    report.evaluationSummary="not_evaluable";
elseif ~isempty(report.alertedRows) || report.includeResolutionExcluded.status=="inadmissible" || ...
        report.removeAlerted.status=="inadmissible"
    report.evaluationSummary="alerts";
else
    report.evaluationSummary="no_alerts";
end

    function [fit,groupMap,reason]=representativeFit(selected,statistic)
        fit=[];groupMap=table();reason="empty_selection";
        if ~any(selected),return;end
        try
            [exp,groupMap]=reduceOceAlphaGammaGroups(assembly,selected,statistic);
        catch exception
            if strcmp(exception.identifier,'lamb:study:MixedGroupFrequency')
                reason="mixed_observed_frequencies";
                return
            end
            rethrow(exception)
        end
        try
            fit=lamb.fitting.acoustoelastic_alpha_gamma.aeAlphaGammaFitDispersion(exp,physical,options);
        catch exception
            if ~strcmp(exception.identifier,'lamb:aeAlphaGamma:NumericalRange'),rethrow(exception);end
            reason="numerical_range";
        end
    end

    function out=sensitivity(selected)
        if isequal(selected,mask)
            fit=pooled;
        else
            fit=representativeFit(selected,@mean);
        end
        out=struct('status',"inadmissible",'theta_Pa',theta(fit),'difference_Pa',NaN);
        if ~isempty(fit) && fit.accepted
            out.status="accepted";
            out.difference_Pa=out.theta_Pa-report.theta_Pa;
        end
    end
end

function value=theta(fit)
value=NaN;
if ~isempty(fit),value=fit.alpha_Pa-fit.gamma_Pa;end
end

function flag=isSignOnly(fit)
% Positive-moduli candidate rejected solely by the native tensile-sign rule.
flag=~isempty(fit) && ~fit.accepted && ~isempty(fit.reasons) && ...
    all(ismember(fit.reasons,["outside_tensile_model_support","tensile_boundary_unresolved"])) && ...
    fit.alpha_Pa>0 && fit.gamma_Pa>0;
end

function critical=t95(df)
% Two-sided Student t critical value, using base MATLAB's inverse beta CDF.
b=betaincinv(0.05,df/2,0.5);
critical=sqrt(df*(1-b)/b);
end
