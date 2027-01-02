function tests=test_oce_rl_group_mean()
tests=functiontests(localfunctions);
end

function testBalancedReductionsGiveTheSameModulus(t)
for mode=["QH","Pulse"]
    [a,~,config]=fixture(mode,true(9,1));
    [means,joint]=bothFits(a,config,mode);
    verifyEqual(t,means.Cp_exp_mps,mean(reshape(a.experimental.Cp_mps,3,[]),1)','AbsTol',1e-12);
    verifyEqual(t,means.bestParams.mu,joint.bestParams.mu,'RelTol',1e-6);
    verifyEqual(t,joint.Cp_exp_mps,a.experimental.Cp_mps);
end
end

function testMissingRepetitionsKeepEqualGroupWeights(t)
mask=true(9,1);mask([2 3 7])=false;
for mode=["QH","Pulse"]
    [a,rows,config]=fixture(mode,mask);
    original=a.experimental;
    [means,joint]=bothFits(a,config,mode);
    cp=original.Cp_mps;
    verifyEqual(t,means.Cp_exp_mps,[cp(1);mean(cp(4:6));mean(cp(8:9))],'AbsTol',1e-12);
    verifyEqual(t,a.groupMap.sourceRows,{1;[4;5;6];[8;9]});
    verifyGreaterThan(t,abs(means.bestParams.mu/joint.bestParams.mu-1),1e-4);
    report=evaluateOceRlGroupMeanStatistics(a,rows,means,mode,config);
    verifyEqual(t,report.usedRows,find(mask));
    verifyEqual(t,report.excludedRows,find(~mask));
    verifyEqual(t,a.experimental,original);
    if mode=="QH"
        verifyEqual(t,report.precision.df,3);
        verifyEqual(t,report.precision.status,"available");
    else
        % Acquisition 1 is the only contributor to bin 1.
        verifyEqual(t,report.precision.reason,"deletion_removes_group");
        verifyTrue(t,all(isnan(report.interval95_Pa)));
    end
end
end

function testQhIntervalMatchesRefittedDerivative(t)
[a,rows,config]=fixture("QH",true(9,1));
native=bothFits(a,config,"QH");
report=evaluateOceRlGroupMeanStatistics(a,rows,native,"QH",config);
verifyEqual(t,report.estimator,"group_mean");
verifyEqual(t,report.precision.method,"group_mean_log_speed_delta");
verifyEqual(t,report.precision.df,6);
% Independent derivative: refit after moving each mean.
C=native.Cp_exp_mps;slope=zeros(size(C));
for j=1:numel(C)
    step=1e-3*C(j);
    plus=native.problem.experimental;minus=plus;
    plus.Cp_mps(j)=C(j)+step;minus.Cp_mps(j)=C(j)-step;
    slope(j)=(modulus(plus,config)-modulus(minus,config))/(2*step);
end
logC=reshape(log(rows.Cp_mps),3,[]);
variance=sum((logC-mean(logC,1)).^2,'all')/6;
expected=2.44691185114497*sqrt(variance*sum((slope.*C).^2/3));
verifyEqual(t,report.precision.hw95,expected,'RelTol',1e-4);
verifyEqual(t,report.interval95_Pa,report.mu_Pa+[-1 1]*report.precision.hw95);
end

function testPulseIntervalDeletesAcquisitionsNotBins(t)
[a,rows,config]=fixture("Pulse",true(9,1));
native=bothFits(a,config,"Pulse");
report=evaluateOceRlGroupMeanStatistics(a,rows,native,"Pulse",config);
cp=reshape(rows.Cp_mps,3,[]);deleted=zeros(3,1);
for j=1:3
    exp=native.problem.experimental;exp.Cp_mps=mean(cp((1:3)~=j,:),1)';
    deleted(j)=modulus(exp,config);
end
verifyEqual(t,report.precision.deletionEstimates.sourceIndex,(1:3)');
verifyEqual(t,report.precision.deletionEstimates.mu_Pa,deleted,'RelTol',1e-9);
expected=4.30265272974946*sqrt(2/3*sum((deleted-mean(deleted)).^2));
verifyEqual(t,report.precision.hw95,expected,'RelTol',1e-6);
% More bins per acquisition add no degrees of freedom.
f=[800;1200;3000;8000];
[a,rows]=observations("Pulse",repelem(f,3),repmat([3.9;4;4.1],4,1).*repelem([1;1.1;1.3;1.4],3),true(12,1));
native=bothFits(a,config,"Pulse");
report=evaluateOceRlGroupMeanStatistics(a,rows,native,"Pulse",config);
verifyEqual(t,report.groupCount,4);
verifyEqual(t,report.precision.df,2);
end

function testUnavailableIntervalsStateTheReason(t)
[a,rows,config]=fixture("QH",logical([1 0 0 1 0 0 1 0 0]'));
native=bothFits(a,config,"QH");
report=evaluateOceRlGroupMeanStatistics(a,rows,native,"QH",config);
verifyEqual(t,report.precision.reason,"no_within_group_replication");
[a,rows,config]=fixture("QH",true(9,1));
config.bounds.mu_Pa=[1000 2000];config.initialGuess.mu_Pa=1500;
native=bothFits(a,config,"QH");
report=evaluateOceRlGroupMeanStatistics(a,rows,native,"QH",config);
verifyEqual(t,report.precision.status,"unavailable");
verifyEqual(t,report.precision.reason,"inadmissible_optimum");
verifyTrue(t,all(isnan(report.interval95_Pa)));
% With a narrow range, fminbnd stops farther from the bound than 1e-6 of the range.
config.bounds.mu_Pa=[2000 2020];config.initialGuess.mu_Pa=2010;
native=bothFits(a,config,"QH");
report=evaluateOceRlGroupMeanStatistics(a,rows,native,"QH",config);
verifyGreaterThan(t,native.upperBounds-native.xBest,1e-6*20);
verifyEqual(t,report.precision.reason,"inadmissible_optimum");
end

function testInfiniteBoundsKeepInteriorOptimaAndRejectFiniteBounds(t)
[a,rows,config]=fixture("QH",true(9,1));
[finite,ae]=comparedFits(a,config,"QH");
expected=evaluateOceRlGroupMeanStatistics(a,rows,finite.nativeResult,"QH",config);
reference=compareOceGroupMeanFits(finite,ae);
mu=finite.nativeResult.bestParams.mu;
for bounds={[1000 Inf],[-Inf 200000],[-Inf Inf]}
    config.bounds.mu_Pa=bounds{1};
    rl=comparedFits(a,config,"QH");
    report=evaluateOceRlGroupMeanStatistics(a,rows,rl.nativeResult,"QH",config);
    verifyEqual(t,report.precision.status,"available");
    verifyEqual(t,report.interval95_Pa,expected.interval95_Pa,'RelTol',1e-6);
    verifyEqual(t,compareOceGroupMeanFits(rl,ae).models.rmse_mps,reference.models.rmse_mps,'RelTol',1e-6);
end
for bounds={[1.2*mu Inf],[-Inf .8*mu],[1.2*mu 2*mu],[.5*mu .8*mu]}
    config.bounds.mu_Pa=bounds{1};
    config.initialGuess.mu_Pa=mean(max(min(bounds{1},2*mu),.5*mu));
    rl=comparedFits(a,config,"QH");
    report=evaluateOceRlGroupMeanStatistics(a,rows,rl.nativeResult,"QH",config);
    verifyEqual(t,report.precision.reason,"inadmissible_optimum");
    verifyEqual(t,compareOceGroupMeanFits(rl,ae).reason,"inadmissible_optimum: RayleighLamb");
end
end

function testBoundCheckFollowsTheTolXOfEachOptimizer(t)
[a,~,config]=fixture("QH",true(9,1));
mu=bothFits(a,config,"QH").bestParams.mu;
config.fitOptions.optimizerOptions=optimset('Display','off','TolX',1);
bound=1.2*mu;
distance=zeros(1,8);
for k=1:8 % fminsearch stops at a distance that depends on the start.
    config.bounds.mu_Pa=[bound Inf];config.initialGuess.mu_Pa=(1+k/100)*bound;
    native=bothFits(a,config,"QH");
    distance(k)=native.xBest-bound;
    verifyFalse(t,isRegularRlOptimum(native));
end
verifyGreaterThan(t,max(distance),2/3+1e-3);
config.bounds.mu_Pa=[bound 2*mu];
verifyFalse(t,isRegularRlOptimum(bothFits(a,config,"QH")));
config.initialGuess.mu_Pa=1.1*mu;
for bounds={[mu-4 Inf],[mu-1.5 2*mu]}
    config.bounds.mu_Pa=bounds{1};
    verifyTrue(t,isRegularRlOptimum(bothFits(a,config,"QH")));
end
% TolX = 1e-4 is no distance in metres for the thickness of a two-parameter fit.
joint=struct('xBest',[35000;5e-4],'lowerBounds',[1000;3e-4],'upperBounds',[200000;8e-4], ...
    'optimizer',struct('name',"fminsearch",'exitFlag',1),'problem',struct('fitOptions',struct(), ...
    'optimizerOptions',struct('fminsearch',optimset('TolX',1e-4))));
verifyTrue(t,isRegularRlOptimum(joint));
end

function testOptionsAreIndependentAndLimitedToRlA0Ridge(t)
root=tempname;mkdir(root);cleanup=onCleanup(@()rmdir(root,'s')); %#ok<NASGU>
study=struct('experimentRoot',string(root),'subexperimentId',"one",'excitationMode',"QH", ...
    'conditionId',"state",'scanAxisIndex',1,'direction',"left",'estimator',"kf_ridge", ...
    'curve',"raw",'thicknessPolicy',"oce_directional_per_acquisition", ...
    'fitFrequencySelection',"resolution_policy",'fitConfig',struct('branchName',"A0"));
resolveOceInversionPaths(study,"RayleighLamb");
verifyError(t,@()resolveOceInversionPaths(study,"AEAlphaGamma"),'lamb:study:AlphaGammaGroupThickness');
study.fitFrequencySelection="interval";study.reduction="group_mean";
verifyError(t,@()resolveOceInversionPaths(study,"RayleighLamb"),'lamb:study:AlphaGammaGroupThickness');
study.thicknessPolicy="oce_median_per_case";
resolveOceInversionPaths(study,"RayleighLamb");
for family=["mRLFE","AcoustoelasticIOPHGO"]
    verifyError(t,@()resolveOceInversionPaths(study,family),'lamb:study:AlphaGammaPolicy');
end
changed=study;changed.fitConfig.branchName="S0";
verifyError(t,@()resolveOceInversionPaths(changed,"RayleighLamb"),'lamb:study:AlphaGammaPolicy');
changed=study;changed.estimator="phase_gradient";
verifyError(t,@()resolveOceInversionPaths(changed,"RayleighLamb"),'lamb:study:AlphaGammaPolicy');
end

function testComparisonUsesIdenticalMeansAndNeverASubset(t)
[a,~,config]=fixture("QH",true(9,1));
[rl,ae,physical]=comparedFits(a,config,"QH");
c=compareOceGroupMeanFits(rl,ae);
verifyEqual(t,c.status,"available");
observed=rl.nativeResult.Cp_exp_mps;
physical.alpha_Pa=ae.nativeResult.alpha_Pa;physical.gamma_Pa=ae.nativeResult.gamma_Pa;
mode=lamb.models.acoustoelastic_alpha_gamma.aeAlphaGammaSolveDispersion([800;3000;8000],physical);
verifyEqual(t,c.models.rmse_mps, ...
    [rl.nativeResult.metrics.RMSE;sqrt(mean((mode.phaseVelocity_mps-observed).^2))],'RelTol',1e-12);
verifyEqual(t,c.groups.meanCp_mps,observed);
verifyEqual(t,c.repetitions.Cp_mps,a.experimental.Cp_mps);
checkFigure(t,c,true);

% No AE alpha-gamma prediction: the RL value is withheld too.
missing=ae;missing.nativeResult.diagnostics.physicalCandidate=false;
c=compareOceGroupMeanFits(rl,missing);
verifyEqual(t,c.status,"unavailable");
verifyEqual(t,c.reason,"no_valid_prediction: AEAlphaGamma");
verifyTrue(t,all(isnan(c.models.rmse_mps)));
verifyEqual(t,c.groups.rayleighLambCp_mps,rl.nativeResult.Cp_fit_mps);
checkFigure(t,c,false);
% An RL fit stopped at a bound has the same effect.
bounded=config;bounded.bounds.mu_Pa=[1000 2000];bounded.initialGuess.mu_Pa=1500;
c=compareOceGroupMeanFits(comparedFits(a,bounded,"QH"),ae);
verifyEqual(t,c.status,"unavailable");
verifyTrue(t,all(isnan(c.models.rmse_mps)));
verifyEqual(t,c.reason,"inadmissible_optimum: RayleighLamb");
verifyTrue(t,all(isnan(c.groups.rayleighLambCp_mps)));

% Predictions come from the fitted parameters, not from the stored curve.
changed=rl;changed.nativeResult.Cp_fit_mps=changed.nativeResult.Cp_fit_mps+5;
verifyEqual(t,compareOceGroupMeanFits(changed,ae),compareOceGroupMeanFits(rl,ae));
changed=rl;changed.nativeResult.allParams.mu=2*changed.nativeResult.allParams.mu;
verifyGreaterThan(t,compareOceGroupMeanFits(changed,ae).models.rmse_mps(1),rl.nativeResult.metrics.RMSE+.1);

changed=ae;changed.assembly.experimental.Cp_mps(1)=changed.assembly.experimental.Cp_mps(1)+1;
verifyError(t,@()compareOceGroupMeanFits(rl,changed),'lamb:study:ComparisonMismatch');
changed=ae;changed.nativeResult.physical.thickness_m=6e-4;
verifyError(t,@()compareOceGroupMeanFits(rl,changed),'lamb:study:ComparisonMismatch');
changed=rl;changed.assembly=rmfield(changed.assembly,'groupMap');
verifyError(t,@()compareOceGroupMeanFits(changed,ae),'lamb:study:ComparisonReduction');
end

function testPulseSamplingChangesOnlyTheDrawnObservations(t)
mask=true(9,1);mask(5)=false;
[a,~,config]=fixture("Pulse",mask);
[rl,ae]=comparedFits(a,config,"Pulse");
complete=rl;complete.graphicSamplingMapping=a.lineage;
complete=compareOceGroupMeanFits(complete,ae);
verifyTrue(t,all(complete.repetitions.sampledForDisplay));
% Bin 2 of acquisition 2 is sampled but excluded from the fit, so it stays hidden.
rl.graphicSamplingMapping=table([1;2;3],[2;2;3],'VariableNames',{'sourceIndex','sourceBinIndex'});
c=compareOceGroupMeanFits(rl,ae);
verifyEqual(t,c.repetitions.row(c.repetitions.sampledForDisplay),[4;9]);
verifyEqual(t,c.groups.sampledForDisplay,[false;true;true]);
verifyEqual(t,c.models,complete.models);
verifyEqual(t,removevars(c.groups,'sampledForDisplay'),removevars(complete.groups,'sampledForDisplay'));
verifyEqual(t,removevars(c.repetitions,'sampledForDisplay'),removevars(complete.repetitions,'sampledForDisplay'));
checkFigure(t,c,true);
% Without a mapping only the predictions are drawn.
rl.graphicSamplingMapping=table();
c=compareOceGroupMeanFits(rl,ae);
verifyFalse(t,any(c.repetitions.sampledForDisplay));
verifyEqual(t,c.models,complete.models);
fig=plotGroupMeanModelComparison(c,"case",'Visible',"off");
cleanup=onCleanup(@()close(fig)); %#ok<NASGU>
verifyEqual(t,sort(string(get(findall(fig,'Type','line'),'Tag'))),["alphaGammaCp_mps";"rayleighLambCp_mps"]);
end

function testFigureFlagsRejectedAndExactFits(t)
mask=true(9,1);mask(7:9)=false;
[a,~,config]=fixture("QH",mask);
[rl,ae]=comparedFits(a,config,"QH");
ae.nativeResult.accepted=false;
c=compareOceGroupMeanFits(rl,ae);
verifyEqual(t,c.models.parameterCount,[1;2]);
fig=plotGroupMeanModelComparison(c,["sample";"case"],'Visible',"off");
cleanup=onCleanup(@()close(fig)); %#ok<NASGU>
names=string(get(findall(fig,'Type','line'),'DisplayName'));
verifyEqual(t,nnz(contains(names,"not natively accepted")),1);
note=string(findobj(fig,'Type','axes').Subtitle.String);
verifyTrue(t,any(contains(note,"not informative: AE-")));
verifyFalse(t,any(contains(note,"Rayleigh")));
end

function checkFigure(t,comparison,hasBoth)
fig=plotGroupMeanModelComparison(comparison,"case",'Visible',"off");
cleanup=onCleanup(@()close(fig)); %#ok<NASGU>
verifyEqual(t,fig.UserData,comparison);
means=findall(fig,'Tag','comparison_means');
verifyEqual(t,means.YData(:),comparison.groups.meanCp_mps(comparison.groups.sampledForDisplay));
repetitions=findall(fig,'Tag','comparison_repetitions');
verifyEqual(t,repetitions.YData(:),comparison.repetitions.Cp_mps(comparison.repetitions.sampledForDisplay));
curve=findall(fig,'Tag','rayleighLambCp_mps');
verifyEqual(t,curve.YData(:),comparison.groups.rayleighLambCp_mps);
curve=findall(fig,'Tag','alphaGammaCp_mps');
verifyNumElements(t,curve,double(hasBoth));
if hasBoth,verifyEqual(t,curve.YData(:),comparison.groups.alphaGammaCp_mps);end
names=string(get(findall(fig,'Type','line'),'DisplayName'));
verifyEqual(t,any(contains(names,"RMSE")),hasBoth);
end

function [rl,ae,physical]=comparedFits(a,config,mode)
physical=struct('density_kgpm3',config.fixedParams.density_kgpm3,'thickness_m',config.fixedParams.thickness_m);
rl=struct('assembly',a,'nativeResult',bothFits(a,config,mode),'graphicSamplingMapping',table());
ae=struct('assembly',a,'nativeResult',lamb.fitting.acoustoelastic_alpha_gamma.aeAlphaGammaFitDispersion( ...
    reduceOceAlphaGammaGroups(a,a.experimental.validMask,@mean),physical));
end

function [means,joint]=bothFits(a,config,mode)
study=struct('existingNativeResult',[],'existingAssembly',[],'resultFile',"", ...
    'reuseOnly',false,'excitationMode',mode,'estimator',"kf_ridge",'reduction',"group_mean");
means=fitOceInversionNative(study,a,a.experimental,config,struct(),strings(0,1),"RayleighLamb");
if nargout<2,return;end
study.reduction="native_rows";
joint=fitOceInversionNative(study,rmfield(a,'groupMap'),a.experimental,config,struct(),strings(0,1),"RayleighLamb");
end

function value=modulus(experimental,config)
fit=lamb.fitting.rayleigh_lamb.rlFitDispersionData(experimental,config);
value=fit.bestParams.mu;
end

function [a,rows,config]=fixture(mode,mask)
% Three groups and three acquisitions, with unequal scatter and model misfit.
cp=repelem([4;5;6],3).*[.98;1;1.02;.97;1;1.03;.99;1;1.05];
[a,rows]=observations(mode,repelem([800;3000;8000],3),cp,mask);
config=struct('branchName',"A0",'freeParams',"mu_Pa", ...
    'fixedParams',struct('density_kgpm3',1070,'thickness_m',5e-4,'poisson_ratio',.4999), ...
    'initialGuess',struct('mu_Pa',30000),'bounds',struct('mu_Pa',[1000 200000]));
end

function [a,rows]=observations(mode,f,cp,mask)
n=numel(f);[~,~,group]=unique(f);
source=repmat((1:3)',n/3,1);
if mode=="QH",source=(1:n)';end % One acquisition per frequency and repetition.
a.experimental=struct('frequency_Hz',f,'Cp_mps',cp,'validMask',mask, ...
    'conditionId',"one",'directionId',"left");
if mode=="QH"
    a.physicalFrequency_Hz=f;
else
    a.lineage=table(source,group,'VariableNames',{'sourceIndex','sourceBinIndex'});
end
a.groupMap=mapOceAlphaGammaGroups(a,mask);
rows=table(cp,source,mask,'VariableNames',{'Cp_mps','sourceIndex','validMask'});
end
