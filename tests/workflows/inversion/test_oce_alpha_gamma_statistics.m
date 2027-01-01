function tests=test_oce_alpha_gamma_statistics()
tests=functiontests(localfunctions);
end

function testResolutionReasonsAndIndependentAlerts(t)
f=[10;10;10;20;20;20;30;40];
k=[1;2;12;15;16;50;20;20];
source=[1;2;3;1;2;3;1;1];
direct=[true(7,1);false];
diagnostic=false(8,1);diagnostic(4)=true;
[mask,r]=oceAlphaGammaResolutionPolicy("Pulse",f,f./k,f,source,direct,[10;10;10],diagnostic);
verifyEqual(t,r.policyExclusionReason, ...
    ["below_guard";"below_guard";"below_domain";"";"";"";"single_acquisition";"unsupported"]);
verifyEqual(t,mask,[false(3,1);true(3,1);false(2,1)]);
verifyEqual(t,r.resolutionRelaxedMask,[true(6,1);false(2,1)]);
verifyTrue(t,r.alertConsensusDeviation(6));
verifyTrue(t,r.alertDiagnosticNotEvaluable(4));
verifyEqual(t,r.robustTriggerEvaluated,mask);
[~,qh]=oceAlphaGammaResolutionPolicy("QH",f,f./k,f,source,direct,[10;10;10],diagnostic);
verifyEqual(t,qh.resolutionRelaxedMask,direct);
end

function testPulseReplicationAfterResolutionAndFixedDeletionGroups(t)
[a,~,p,review,~]=fixture();
f=repelem([800;900;3000;8000],3);
cp=[repmat(3.9,3,1);4.2;4.6;4.6;repmat(5,3,1);repmat(6,3,1)];
source=repmat((1:3)',4,1);
bins=repelem((1:4)',3);
diagnostic=f==900 & source~=1;
[mask,policy]=oceAlphaGammaResolutionPolicy("Pulse",f,cp,bins,source,true(size(f)), ...
    repmat(200,3,1),diagnostic);
verifyEqual(t,mask,f~=900);
verifyEqual(t,policy.policyExclusionReason(f==900),["single_acquisition";"below_guard";"below_guard"]);
verifyTrue(t,all(policy.resolutionRelaxedMask(f==900)));
verifyFalse(t,any(policy.robustTriggerEvaluated));
% Exercise the statistical safeguard directly with the former selection:
% deletion 1 loses 900 Hz but leaves three otherwise admissible bins.
r=policy;
r.Cp_mps=cp;r.sourceIndex=source;
r.validMask=mask | (f==900 & source==1);
a.experimental.frequency_Hz=f;a.experimental.Cp_mps=cp;a.experimental.validMask=r.validMask;
a.lineage=table(bins,'VariableNames',{'sourceBinIndex'});
p.thickness_m=4e-4;
[exp,a.groupMap]=reduceOceAlphaGammaGroups(a,r.validMask,@mean);
native=lamb.fitting.acoustoelastic_alpha_gamma.aeAlphaGammaFitDispersion(exp,p);
s=evaluateOceAlphaGammaStatistics(a,r,native,"Pulse",review,"group_mean");
verifyEqual(t,s.precision.status,"unavailable");
verifyEqual(t,s.precision.reason,"deletion_removes_group");
verifyTrue(t,isnan(s.precision.deletionEstimates.theta_Pa(1)));
verifyTrue(t,all(isfinite(s.precision.deletionEstimates.theta_Pa(2:3))));
r.validMask=mask;
a.experimental.validMask=mask;
[exp,a.groupMap]=reduceOceAlphaGammaGroups(a,mask,@mean);
native=lamb.fitting.acoustoelastic_alpha_gamma.aeAlphaGammaFitDispersion(exp,p);
s=evaluateOceAlphaGammaStatistics(a,r,native,"Pulse",review,"group_mean");
verifyEqual(t,s.precision.status,"available");
verifyEqual(t,s.precision.hw95,0,'AbsTol',1e-8);
verifyEqual(t,r.alertDiagnosticNotEvaluable,diagnostic);
verifyFalse(t,any(r.alertConsensusDeviation | r.alertRobustTrigger));
verifyEmpty(t,s.alertedRows);
verifyEqual(t,s.evaluationSummary,"no_alerts");
relaxed=reduceOceAlphaGammaGroups(a,true(size(f)),@mean);
expected=nativeTheta(relaxed,p)-s.theta_Pa;
verifyNotEqual(t,expected,0);
verifyEqual(t,s.includeResolutionExcluded.difference_Pa,expected,'AbsTol',1e-8);
end

function testRobustAlertsRetainOutliers(t)
groups=repelem((1:5)',3);
cp=repmat([1;1.01;1.02],5,1);cp(9)=2;
for mode=["QH","Pulse"]
    [mask,r]=oceAlphaGammaResolutionPolicy(mode,groups,cp,groups,repmat((1:3)',5,1), ...
        true(15,1),repmat(.1,3,1),false(15,1));
    verifyTrue(t,all(mask));
    verifyTrue(t,all(r.robustTriggerEvaluated));
    verifyTrue(t,r.alertRobustTrigger(9));
    verifyEqual(t,nnz(r.alertRobustTrigger),1);
end
% Four-acquisition Pulse bins cannot supply either size-specific scale.
groups=repelem((1:5)',4);
[mask,r]=oceAlphaGammaResolutionPolicy("Pulse",groups,repmat([1;1.01;1.02;2],5,1), ...
    groups,repmat((1:4)',5,1),true(20,1),repmat(.1,4,1),false(20,1));
verifyTrue(t,all(mask));
verifyFalse(t,any(r.robustTriggerEvaluated | r.alertRobustTrigger));
end

function testGroupingAndNativeRoutes(t)
[a,rows,p,review,native]=fixture();
[rep,map]=reduceOceAlphaGammaGroups(a,rows.validMask,@mean);
verifyEqual(t,rep.Cp_mps,[4;5;6],'AbsTol',eps(6));
verifyEqual(t,map.sourceRows,{[1;2;3];[4;5;6];[7;8;9]});
s=struct('existingNativeResult',[],'existingAssembly',[],'resultFile',"", ...
    'fitOptions',struct(),'reuseOnly',false,'excitationMode',"Pulse",'reduction',"group_mean");
actual=fitOceInversionNative(s,a,a.experimental,p,review,[],"AEAlphaGamma");
verifyEqual(t,actual,native);
s.reduction="native_rows";
joint=fitOceInversionNative(s,a,a.experimental,p,review,[],"AEAlphaGamma");
verifyEqual(t,joint,lamb.fitting.acoustoelastic_alpha_gamma.aeAlphaGammaFitDispersion(a.experimental,p));
a.physicalFrequency_Hz=a.experimental.frequency_Hz;
a.experimental.frequency_Hz(1)=a.experimental.frequency_Hz(1)+eps(a.experimental.frequency_Hz(1));
verifyError(t,@()reduceOceAlphaGammaGroups(a,rows.validMask,@mean),'lamb:study:MixedGroupFrequency');
end

function testQhDeltaAndExtrapolation(t)
[a,r,p,review,native]=fixture();
a.physicalFrequency_Hz=a.experimental.frequency_Hz;
a.measuredThickness_m=p.thickness_m*ones(height(r),1);
original=native;
stats=evaluateOceAlphaGammaStatistics(a,r,native,"QH",review,"group_mean");
verifyEqual(t,stats.evaluationSummary,"no_alerts");
verifyEqual(t,stats.precision.df,6);
x=native.etaSquared;
verifyEqual(t,stats.E_ext,(1-mean(x))/std(x,1));
verifyEqual(t,stats.etaSquaredWindow,[min(x) max(x)]);
% Independent finite difference of the whole native estimate, including
% the change in eta squared on both sides of the normal equations.
C=native.experimental.Cp_mps;
slope=zeros(size(C));
for j=1:numel(C)
    step=1e-5*C(j);
    plus=native.experimental;minus=plus;
    plus.Cp_mps(j)=C(j)+step;minus.Cp_mps(j)=C(j)-step;
    slope(j)=(nativeTheta(plus,p)-nativeTheta(minus,p))/(2*step);
end
logC=reshape(log(r.Cp_mps),3,[]);
pooledVariance=sum((logC-mean(logC,1)).^2,'all')/6;
expected=2.44691185114497*sqrt(pooledVariance*sum((slope.*C).^2/3));
verifyEqual(t,stats.precision.hw95,expected,'RelTol',1e-7);
verifyEqual(t,native,original);
verifyEqual(t,stats,evaluateOceAlphaGammaStatistics(a,r,native,"QH",review,"group_mean"));
end

function testPulseJackknifeAndSensitivity(t)
[a,r,p,review,native]=fixture();
r.alertConsensusDeviation(1)=true;
s=evaluateOceAlphaGammaStatistics(a,r,native,"Pulse",review,"group_mean");
cp=reshape(r.Cp_mps,3,[]);
deleted=zeros(3,1);
for j=1:3
    exp=native.experimental;exp.Cp_mps=mean(cp((1:3)~=j,:),1)';
    deleted(j)=nativeTheta(exp,p);
end

expected=4.30265272974946*sqrt(2/3*sum((deleted-mean(deleted)).^2));
verifyEqual(t,s.precision.hw95,expected,'RelTol',1e-11);
verifyEqual(t,s.precision.deletionEstimates.theta_Pa,deleted,'AbsTol',1e-8);
exp=native.experimental;exp.Cp_mps(1)=mean(cp(2:3,1));
verifyEqual(t,s.removeAlerted.difference_Pa,nativeTheta(exp,p)-s.theta_Pa,'AbsTol',1e-8);
verifyEqual(t,s.evaluationSummary,"alerts");
verifyEqual(t,s.alertedRows,1);
verifyEqual(t,s.includeResolutionExcluded.difference_Pa,0);
r.alertConsensusDeviation(:)=true;
s=evaluateOceAlphaGammaStatistics(a,r,native,"Pulse",review,"group_mean");
verifyEqual(t,s.removeAlerted.status,"inadmissible");
% Restore only policy-excluded direct rows; unsupported rows stay excluded.
r.alertConsensusDeviation(:)=false;
r.qualityMask(9)=false;
r.resolutionRelaxedMask=r.qualityMask;
r.validMask([1 6 9])=false;
r.policyExclusionReason([1 6 9])=["below_guard";"below_domain";"unsupported"];
a.experimental.validMask=r.validMask;
[exp,a.groupMap]=reduceOceAlphaGammaGroups(a,r.validMask,@mean);
native=lamb.fitting.acoustoelastic_alpha_gamma.aeAlphaGammaFitDispersion(exp,p);
s=evaluateOceAlphaGammaStatistics(a,r,native,"Pulse",review,"group_mean");
exp.Cp_mps(1)=mean(cp(:,1));
exp.Cp_mps(2)=mean(cp(:,2));
verifyEqual(t,s.includeResolutionExcluded.difference_Pa,nativeTheta(exp,p)-s.theta_Pa,'AbsTol',1e-8);
end

function testResolutionSensitivityKeepsSingletonBinExcluded(t)
[a,r,p,review,~]=fixture();
a.experimental.frequency_Hz(1)=10000;
a.experimental.Cp_mps(1)=15;
a.lineage.sourceBinIndex(1)=4;
r.Cp_mps=a.experimental.Cp_mps;
[r.validMask,policy]=oceAlphaGammaResolutionPolicy("Pulse",a.experimental.frequency_Hz, ...
    r.Cp_mps,a.lineage.sourceBinIndex,r.sourceIndex,r.qualityMask,ones(3,1),false(9,1));
r.policyExclusionReason=policy.policyExclusionReason;
r.resolutionRelaxedMask=policy.resolutionRelaxedMask;
verifyEqual(t,r.policyExclusionReason,["single_acquisition";strings(8,1)]);
verifyEqual(t,r.resolutionRelaxedMask,r.validMask);
a.experimental.validMask=r.validMask;
[exp,a.groupMap]=reduceOceAlphaGammaGroups(a,r.validMask,@mean);
native=lamb.fitting.acoustoelastic_alpha_gamma.aeAlphaGammaFitDispersion(exp,p);
s=evaluateOceAlphaGammaStatistics(a,r,native,"Pulse",review,"group_mean");
verifyEqual(t,s.includeResolutionExcluded.difference_Pa,0);
end

function testUnavailableDeletionAndMixedPulseBin(t)
[a,r,p,review,~]=fixture();
% Dropping acquisition 1 leaves only one group even though the pooled
% selection covers three. Do not compute a jackknife from fewer deletions.
r.sourceIndex(:)=1;r.sourceIndex(1)=2;
[exp,a.groupMap]=reduceOceAlphaGammaGroups(a,r.validMask,@mean);
native=lamb.fitting.acoustoelastic_alpha_gamma.aeAlphaGammaFitDispersion(exp,p);
s=evaluateOceAlphaGammaStatistics(a,r,native,"Pulse",review,"group_mean");
verifyEqual(t,s.precision.reason,"deletion_removes_group");
verifyEqual(t,s.evaluationSummary,"not_evaluable");
a.experimental.frequency_Hz(1)=a.experimental.frequency_Hz(1)+1;
verifyError(t,@()reduceOceAlphaGammaGroups(a,r.validMask,@mean),'lamb:study:MixedGroupFrequency');
joint=lamb.fitting.acoustoelastic_alpha_gamma.aeAlphaGammaFitDispersion(a.experimental,p);
s=evaluateOceAlphaGammaStatistics(a,r,joint,"Pulse",review,"native_rows");
verifyEqual(t,s.precision.reason,"mixed_observed_frequencies");
verifyTrue(t,isfinite(s.routes.theta_Pa(3)));
end

function testInfiniteHalfWidthCannotBeSignLimited(t)
[a,r,p,review,native]=fixture();
a.physicalFrequency_Hz=a.experimental.frequency_Hz;
a.measuredThickness_m=p.thickness_m*ones(height(r),1);
native.gamma_Pa=1e200;native.alpha_Pa=native.gamma_Pa;
native.accepted=false;native.reasons="tensile_boundary_unresolved";
s=evaluateOceAlphaGammaStatistics(a,r,native,"QH",review,"group_mean");
verifyEqual(t,s.precision.hw95,Inf);
verifyEqual(t,s.precision.reason,"nonfinite_precision");
verifyFalse(t,s.signLimited);
end

function testSignDiagnosticAndUnavailablePrecision(t)
[a,r,~,review,native]=fixture();
native.alpha_Pa=native.gamma_Pa;
native.accepted=false;
for reasons={"outside_tensile_model_support","tensile_boundary_unresolved", ...
        ["outside_tensile_model_support","rank_deficient"],strings(0,1)}
    native.reasons=reasons{1};
    s=evaluateOceAlphaGammaStatistics(a,r,native,"Pulse",review,"group_mean");
    verifyEqual(t,s.signLimited,isscalar(reasons{1}));
end
native.alpha_Pa=3*native.gamma_Pa;
native.reasons="outside_tensile_model_support";
s=evaluateOceAlphaGammaStatistics(a,r,native,"Pulse",review,"group_mean");
verifyFalse(t,s.signLimited);
a.experimental.validMask(7:9)=false;r.validMask=a.experimental.validMask;
[exp,a.groupMap]=reduceOceAlphaGammaGroups(a,r.validMask,@mean);
native=lamb.fitting.acoustoelastic_alpha_gamma.aeAlphaGammaFitDispersion(exp,native.physical);
s=evaluateOceAlphaGammaStatistics(a,r,native,"Pulse",review,"group_mean");
verifyEqual(t,s.evaluationSummary,"not_evaluable");
verifyEqual(t,s.precision.reason,"insufficient_groups_for_precision");
end

function testSignOnlyDeletionsKeepRepeatability(t)
% Near zero stress, an acquisition deletion can fail only the tensile-sign
% rule. Its candidate still describes repeatability; native acceptance and
% reasons stay as returned by the solver.
mc=@lamb.models.acoustoelastic_alpha_gamma.aeAlphaGammaA0MasterCurve;
p=struct('density_kgpm3',1070,'thickness_m',4e-4);
f=(1500:250:3000)';G=numel(f);gam=2e5;
review=struct('modelBranch',"A0",'thicknessPolicy',"oce_median_per_case", ...
    'thicknessSource',"fixture",'thicknessJustification',"fixture", ...
    'densitySource',"fixture",'modelAssumptionsJustification',"fixture");
for delta=[1e-3 -1e-3]
    C=3*ones(G,1);
    for it=1:200,C=sqrt((gam*(1+delta)-gam*mc(pi*f*p.thickness_m./C).etaSquared)/p.density_kgpm3);end
    cp=reshape(C.*(1+[-.004 0 .004].*linspace(-1,1,G)'),[],1);
    a.experimental=struct('frequency_Hz',repmat(f,3,1),'Cp_mps',cp,'validMask',true(3*G,1), ...
        'conditionId',"one",'directionId',"left");
    a.lineage=table(repmat((1:G)',3,1),'VariableNames',{'sourceBinIndex'});
    r=table(cp,repelem((1:3)',G),true(3*G,1),true(3*G,1),false(3*G,1),false(3*G,1),false(3*G,1), ...
        'VariableNames',{'Cp_mps','sourceIndex','qualityMask','validMask', ...
        'alertConsensusDeviation','alertRobustTrigger','alertDiagnosticNotEvaluable'});
    r.policyExclusionReason=strings(height(r),1);
    r.resolutionRelaxedMask=r.validMask;
    [exp,a.groupMap]=reduceOceAlphaGammaGroups(a,r.validMask,@mean);
    native=lamb.fitting.acoustoelastic_alpha_gamma.aeAlphaGammaFitDispersion(exp,p);
    s=evaluateOceAlphaGammaStatistics(a,r,native,"Pulse",review,"group_mean");
    verifyEqual(t,s.precision.status,"available");
    verifyTrue(t,any(s.precision.deletionEstimates.signOnlyRejected));
    verifyEqual(t,native.accepted,delta>0);
    verifyEqual(t,s.signLimited,delta<0);
end
end

function [a,r,p,review,native]=fixture()
f=repelem([800;3000;8000],3);
cp=repelem([4;5;6],3).*repmat([.98;1;1.02],3,1);
a.experimental=struct('frequency_Hz',f,'Cp_mps',cp,'validMask',true(9,1), ...
    'conditionId',"one",'directionId',"left");
a.lineage=table(repelem((1:3)',3),'VariableNames',{'sourceBinIndex'});
r=table(cp,repmat((1:3)',3,1),true(9,1),true(9,1),false(9,1),false(9,1),false(9,1), ...
    'VariableNames',{'Cp_mps','sourceIndex','qualityMask','validMask', ...
    'alertConsensusDeviation','alertRobustTrigger','alertDiagnosticNotEvaluable'});
p=struct('density_kgpm3',1070,'thickness_m',.0005);
r.policyExclusionReason=strings(height(r),1);
r.resolutionRelaxedMask=r.validMask;
review=struct('modelBranch',"A0",'thicknessPolicy',"oce_median_per_case", ...
    'thicknessSource',"fixture",'thicknessJustification',"fixture", ...
    'densitySource',"fixture",'modelAssumptionsJustification',"fixture");
[exp,a.groupMap]=reduceOceAlphaGammaGroups(a,r.validMask,@mean);
native=lamb.fitting.acoustoelastic_alpha_gamma.aeAlphaGammaFitDispersion(exp,p);
end

function value=nativeTheta(exp,p)
fit=lamb.fitting.acoustoelastic_alpha_gamma.aeAlphaGammaFitDispersion(exp,p);
value=fit.alpha_Pa-fit.gamma_Pa;
end
