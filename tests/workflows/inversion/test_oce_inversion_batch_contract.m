function tests=test_oce_inversion_batch_contract()
%TEST_OCE_INVERSION_BATCH_CONTRACT Relative output, dry-run and model boundary.
tests=functiontests(localfunctions);
end

function testBuildPlansPreservesQhAndPulseCases(testCase)
for mode=["QH","Pulse"]
    checkBuiltPlans(testCase,mode);
end
end

function checkBuiltPlans(testCase,mode)
[config,cleanup]=planningFixture(mode); %#ok<ASGLU>
before=dir(fullfile(config.experiment_root,'**','*'));
plans=buildOceInversionPlans(config);
after=dir(fullfile(config.experiment_root,'**','*'));
verifyEqual(testCase,string({after.name}),string({before.name}));
verifyEqual(testCase,string({after.folder}),string({before.folder}));
% The recovery double logs calls; the production builder writes nothing.
verifyEqual(testCase,nnz(splitlines(string(fileread( ...
    fullfile(config.experiment_root,'recovery-calls.txt'))))=="recover"),1);
verifyEqual(testCase,numel(plans),2);
conditions=[3.442622950819671,3.442622950819672];
periods="";
if mode=="Pulse",periods=["320","166.666666666667"];end
for k=1:2
    plan=plans{k};cases=plan.cases;
    verifyFalse(testCase,plan.execute);
    verifyEqual(testCase,plan.experimentRoot,config.experiment_root);
    verifyEqual(testCase,plan.oceRepositoryRoot,config.oce_repository_root);
    verifyEqual(testCase,plan.inversionsRoot,config.inversions_root);
    verifyEqual(testCase,numel(cases),2*numel(periods)*4);
    verifyEqual(testCase,[cases.scanAxisIndex],repmat([2 2 1 1],1,2*numel(periods)));
    verifyEqual(testCase,[cases.direction],repmat(["right" "left"],1,4*numel(periods)));
    verifyEqual(testCase,numel(unique([cases.conditionId])),2);
    for condition=conditions
        for period=periods
            selected=arrayfun(@(c) c.condition.strain_percent==condition && ...
                c.period_us==period,cases);
            verifyEqual(testCase,nnz(selected),4);
            verifyClass(testCase,cases(find(selected,1)).condition.strain_percent,'double');
        end
    end
    for c=cases
        verifyEqual(testCase,c.experimentId,"synthetic");
        verifyEqual(testCase,c.subexperimentId,"Stretch_1p00000");
        verifyEqual(testCase,c.sampleId,"001");
        verifyEqual(testCase,c.excitationMode,mode);
        verifyEqual(testCase,c.repetitions,["1" "2"]);
        verifyEqual(testCase,c.estimator,"kf_ridge");
        verifyEqual(testCase,c.curve,config.curve);
        verifyEqual(testCase,c.fitFrequencySelection,config.fit_frequency_selection);
        verifyEqual(testCase,c.fitFrequency_Hz,config.fit_frequency_hz);
        verifyEqual(testCase,c.fullBandReviewed,config.full_band_reviewed);
        verifyEqual(testCase,c.plotTargetFrequency_Hz,config.plot_target_frequency_hz);
        verifyEqual(testCase,c.thicknessPolicy,config.thickness_policy);
        verifyEqual(testCase,[c.displayLabel c.displaySubtitle c.outputTag],["" "" ""]);
        verifyEqual(testCase,c.review.densitySource,config.density_source);
        verifyEqual(testCase,c.review.thicknessSource,config.thickness_source);
        verifyEqual(testCase,c.review.thicknessJustification,config.thickness_justification);
        if k==1
            verifyEqual(testCase,c.fitConfig.branchName,"A0");
            verifyEqual(testCase,c.fitConfig.freeParams,"mu_Pa");
            verifyEqual(testCase,c.fitConfig.fixedParams.density_kgpm3,config.material.density_kgpm3);
            verifyEqual(testCase,c.fitConfig.fixedParams.poisson_ratio,config.material.poisson_ratio);
            verifyEqual(testCase,c.fitConfig.fixedParams.thickness_m,config.geometry.thickness_m);
            verifyEqual(testCase,c.fitConfig.initialGuess.mu_Pa,config.rl_mu_initial_guess_Pa);
            verifyEqual(testCase,c.fitConfig.bounds.mu_Pa,config.rl_mu_bounds_Pa);
            verifyEqual(testCase,c.review.fitParameterJustification,config.rl_fit_parameter_justification);
            verifyEqual(testCase,c.review.modelAssumptionsJustification,config.rl_model_assumptions_justification);
            verifyEmpty(testCase,c.observationMask);
            verifyFalse(testCase,isfield(c,'physical'));
        else
            verifyEqual(testCase,c.physical,struct( ...
                'density_kgpm3',config.material.density_kgpm3,'thickness_m',config.geometry.thickness_m));
            verifyEqual(testCase,c.fitOptions,config.ae_alpha_gamma_fit_options);
            verifyEqual(testCase,c.review.modelAssumptionsJustification,config.ae_alpha_gamma_model_assumptions_justification);
            verifyTrue(testCase,isnan(c.thicknessReferenceSourceIndex));
            verifyFalse(testCase,isfield(c,'fitConfig'));
        end
    end
    preview=runOceInversionBatch(plan,config.families(k));
    verifyFalse(testCase,preview.executed);
    verifyTrue(testCase,all(preview.report.status=="planned"));
    verifyTrue(testCase,all(cellfun(@isempty,preview.results)));
end
verifyFalse(testCase,isfolder(config.inversions_root));
end

function testBuildPlansSelectionsAndLiteralConditions(testCase)
[config,cleanup]=planningFixture("Pulse"); %#ok<ASGLU>
config.subexperiments="Stretch_1p00000";
config.families="AEAlphaGamma";config.repetitions="2";
config.scan_axes=1;config.directions="left";
config.inversions_root="";
% Recorded text remains literal, even when it looks numeric.
file=fullfile(config.experiment_root,'fixture-observations.mat');
saved=load(file);observations=saved.observations;
for j=1:numel(observations)
    value="001";
    if observations(j).acquisition_metadata.strain_percent>3.442622950819671,value="1";end
    observations(j).acquisition_metadata.strain_percent=value;
end
save(file,'observations');
plans=buildOceInversionPlans(config);
verifyEqual(testCase,numel(plans),1);
verifyFalse(testCase,isfield(plans{1},'inversionsRoot'));
cases=plans{1}.cases;
verifyEqual(testCase,numel(cases),4);
verifyEqual(testCase,unique(arrayfun(@(c)c.condition.strain_percent,cases)),["001" "1"]);
for c=cases
    verifyClass(testCase,c.condition.strain_percent,'string');
    verifyEqual(testCase,c.repetitions,"2");
    verifyEqual(testCase,c.scanAxisIndex,1);
    verifyEqual(testCase,c.direction,"left");
end
end

function testBuildPlansRejectsMissingSelections(testCase)
[config,cleanup]=planningFixture("QH"); %#ok<ASGLU>
bad=config;bad.subexperiments="absent";
verifyError(testCase,@()buildOceInversionPlans(bad),'lamb:workflow:UnknownSubexperiment');
bad=config;bad.subexperiments=["Stretch_1p00000" "Stretch_1p00000"];
verifyError(testCase,@()buildOceInversionPlans(bad),'lamb:workflow:UnknownSubexperiment');
bad=config;bad.repetitions="3";
verifyError(testCase,@()buildOceInversionPlans(bad),'lamb:workflow:Repetitions');
bad=config;bad.condition_keys="frequency_Hz";
verifyError(testCase,@()buildOceInversionPlans(bad),'lamb:workflow:ConditionKeys');
bad=config;bad.scan_axes=3;
verifyError(testCase,@()buildOceInversionPlans(bad),'lamb:workflow:MissingDirection');
bad=config;bad.families=["AEAlphaGamma" "AEAlphaGamma"];
verifyError(testCase,@()buildOceInversionPlans(bad),'lamb:workflow:Families');
file=fullfile(config.experiment_root,'fixture-observations.mat');
saved=load(file);observations=saved.observations;
observations(end).scientific_result.dispersion.directions(1)=[];
save(file,'observations');
verifyError(testCase,@()buildOceInversionPlans(config),'lamb:workflow:MissingDirection');
end

function testBuildPlansCarriesMrlfeRequestWithoutFitting(testCase)
[config,cleanup]=planningFixture("QH"); %#ok<ASGLU>
config.families="mRLFE";
% mRLFE physics is never filled from the shared RL/AE alpha-gamma material fields.
verifyError(testCase,@()buildOceInversionPlans(config),'lamb:workflow:MrlfeConfiguration');
config.mrlfe_fit_config=struct('branchName',"A0Like",'freeParams',"mu_Pa", ...
    'fixedParams',struct('density_kgpm3',1050,'thickness_m',NaN,'poisson_ratio',.4999, ...
    'etaS_Pas',5,'fluidDensity_kgpm3',1000,'fluidSoundSpeed_mps',1500), ...
    'initialGuess',struct('mu_Pa',15000),'bounds',struct('mu_Pa',[1000 100000]));
config.mrlfe_review=struct('thicknessSource',"Synthetic geometry", ...
    'thicknessJustification',"Synthetic review",'densitySource',"Synthetic density", ...
    'fluidSource',"Synthetic fluid",'fitParameterJustification',"Synthetic mu", ...
    'modelAssumptionsJustification',"Synthetic A0-like");
plans=buildOceInversionPlans(config);
verifyEqual(testCase,numel(plans),1);
plan=plans{1};verifyFalse(testCase,plan.execute);
verifyEqual(testCase,numel(plan.cases),2*4); % two conditions x four signed directions
for c=plan.cases
    verifyEqual(testCase,c.fitConfig,config.mrlfe_fit_config);
    verifyEqual(testCase,c.review,config.mrlfe_review);
    verifyEqual(testCase,c.thicknessPolicy,config.thickness_policy);
    verifyEmpty(testCase,c.observationMask);
    verifyFalse(testCase,isfield(c,'physical'));
end
preview=runOceInversionBatch(plan,"mRLFE");
verifyTrue(testCase,all(preview.report.status=="planned"));
verifyTrue(testCase,all(contains(preview.report.resultFile,"mRLFE")));
verifyTrue(testCase,all(cellfun(@isempty,preview.results)));
verifyFalse(testCase,isfolder(config.inversions_root));
end

function testBuildPlansRoutesMrlfeAndAeIopHgoIndependently(testCase)
[config,cleanup]=planningFixture("QH"); %#ok<ASGLU>
config.families=["mRLFE","AcoustoelasticIOPHGO"];
config.mrlfe_fit_config=struct('branchName',"A0Like",'freeParams',"mu_Pa");
config.mrlfe_review=struct('thicknessSource',"Synthetic");
% The planner copies family inputs unchanged; native validation happens later.
config.ae=struct('branchName',"atlasA0",'executionProfile',"Fast");
config.ae_review=struct('thicknessSource',"Synthetic AE");
plans=buildOceInversionPlans(config);
verifyEqual(testCase,numel(plans),2);
for c=plans{1}.cases
    verifyEqual(testCase,c.thicknessPolicy,config.thickness_policy);
    verifyEqual(testCase,c.fitConfig,config.mrlfe_fit_config);
    verifyFalse(testCase,isfield(c,'ae'));
end
for c=plans{2}.cases
    % AE uses one reviewed scalar thickness in ae, never an OCE policy.
    verifyFalse(testCase,isfield(c,'thicknessPolicy'));
    verifyEqual(testCase,c.ae,config.ae);
    verifyEqual(testCase,c.review,config.ae_review);
    verifyFalse(testCase,isfield(c,'physical')||isfield(c,'fitConfig'));
end
verifyEqual(testCase,numel(plans{1}.cases),numel(plans{2}.cases));
% Missing AE inputs are rejected rather than defaulted.
bad=rmfield(config,'ae_review');
verifyError(testCase,@()buildOceInversionPlans(bad),'MATLAB:nonExistentField');
end

function testConfiguredOceCheckoutRejectsEarlierProducer(testCase)
[config,cleanup]=planningFixture("QH"); %#ok<ASGLU>
competingSrc=fullfile(config.experiment_root,"competing_oce","src");
folder=fullfile(competingSrc,"+oce","+results");mkdir(folder);
competingRecovery=fullfile(folder,"recoverSummaryObservations.m");
writeFixtureFunction(competingRecovery,[ ...
    "function observations=recoverSummaryObservations(varargin)", ...
    "observations=[];","end"]);
addpath(competingSrc,'-begin');
verifyEqual(testCase,string(which('oce.results.recoverSummaryObservations')), ...
    competingRecovery);
verifyError(testCase,@()buildOceInversionPlans(config), ...
    'lamb:workflow:OceRepositoryMismatch');
verifyError(testCase,@()executeOceInversionStudy( ...
    struct(),"AEAlphaGamma",config.oce_repository_root), ...
    'lamb:workflow:OceRepositoryMismatch');
end

function testConfiguredOceCheckoutAcceptsRelativeRoot(testCase)
[config,cleanup]=planningFixture("QH"); %#ok<ASGLU>
originalFolder=pwd;
cd(config.experiment_root);
config.oce_repository_root="oce";
try
    plans=buildOceInversionPlans(config);
catch exception
    cd(originalFolder);
    rethrow(exception);
end
cd(originalFolder);
verifyEqual(testCase,numel(plans),2);
end

function testConfiguredOceCheckoutReportsMissingApi(testCase)
[config,cleanup]=planningFixture("QH"); %#ok<ASGLU>
delete(fullfile(config.oce_repository_root,"src","+oce","+io", ...
    "loadAcquisitionTable.m"));
verifyError(testCase,@()buildOceInversionPlans(config), ...
    'lamb:workflow:OceRepository');
end

function [config,cleanup]=planningFixture(mode)
[root,oceRoot,~,cleanup]=sharedRecoveryFixture(mode);
saved=load(fullfile(root,'fixture-observations.mat'));
template=saved.observations(1);observations=repmat(template,0,1);
conditions=[3.442622950819671,3.442622950819672];
periods="";frequencies=[1000 1500];
if mode=="Pulse",periods=["320","166.666666666667"];frequencies=1000;end
for condition=conditions
    for period=periods
        for rep=["1" "2"]
            for frequency=frequencies
                current=template;
                current.acquisition_metadata.strain_percent=condition;
                current.acquisition_metadata.period_us=period;
                current.acquisition_metadata.rep_id=rep;
                current.acquisition_metadata.frequency_Hz=frequency;
                current.scientific_result.dispersion.directions=struct( ...
                    'scan_axis_index',{2,2,1,1},'direction',{"right","left","left","right"});
                observations(end+1,1)=current; %#ok<AGROW>
            end
        end
    end
end
save(fullfile(root,'fixture-observations.mat'),'observations');
% Precreate the double's call log so file-tree checks detect builder writes.
fid=fopen(fullfile(root,'recovery-calls.txt'),'w');fclose(fid);
config=struct('experiment_root',string(root),'inversions_root',fullfile(string(root),'Inversions'), ...
    'oce_repository_root',string(oceRoot),'subexperiments',"all", ...
    'condition_keys',"strain_percent",'families',["RayleighLamb","AEAlphaGamma"], ...
    'repetitions',"all",'scan_axes',"all",'directions',"all",'curve',"smoothed", ...
    'fit_frequency_selection',"interval",'fit_frequency_hz',[700 1700], ...
    'full_band_reviewed',false,'plot_target_frequency_hz',[1000 1500], ...
    'thickness_policy',"oce_median_per_case", ...
    'material',struct('density_kgpm3',1050,'poisson_ratio',.4999), ...
    'geometry',struct('thickness_m',NaN),'density_source',"Synthetic density", ...
    'thickness_source',"Synthetic geometry",'thickness_justification',"Synthetic review", ...
    'rl_mu_initial_guess_Pa',15000,'rl_mu_bounds_Pa',[1000 100000], ...
    'rl_fit_parameter_justification',"Synthetic mu", ...
    'rl_model_assumptions_justification',"Synthetic RL A0", ...
    'ae_alpha_gamma_model_assumptions_justification',"Synthetic AE alpha-gamma A0", ...
    'ae_alpha_gamma_fit_options',struct());
end

function testManualFullBandRequiresExplicitApproval(testCase)
study=struct('excitationMode',"Pulse",'fitFrequencySelection',"all");
verifyError(testCase,@()prepareOceInversionObservations(study), ...
    'lamb:study:BandReview');
study.fullBandReviewed=false;
verifyError(testCase,@()prepareOceInversionObservations(study), ...
    'lamb:study:BandReview');
end

function testRecordedConditionIdentityDoesNotCollideUnderSanitization(testCase)
keys = "strain_percent";
plus = struct('strain_percent',"1.5e+01");
minus = struct('strain_percent',"1.5e-01");
left = oceInversionConditionId(keys,plus);
right = oceInversionConditionId(keys,minus);
verifyNotEqual(testCase,left,right);
verifyEqual(testCase,left,oceInversionConditionId(keys,plus));
verifyTrue(testCase,~isempty(regexp(char(left),'^[A-Za-z0-9_.-]+$','once')));
verifyNotEqual(testCase,oceInversionConditionId(keys,struct('strain_percent',1)), ...
    oceInversionConditionId(keys,struct('strain_percent',"1")));
% Human-readable labels are compact but the fingerprint uses exact doubles.
precise=struct('strain_percent',3.442622950819671);
close=struct('strain_percent',3.442622950819672);
first=oceInversionConditionId(keys,precise);
second=oceInversionConditionId(keys,close);
verifyNotEmpty(testCase,regexp(char(first),'^Strain_3_44pct_[0-9a-f]{8}$','once'));
verifyNotEmpty(testCase,regexp(char(second),'^Strain_3_44pct_[0-9a-f]{8}$','once'));
verifyNotEqual(testCase,first,second);
verifyEqual(testCase,first,oceInversionConditionId(keys,precise));
% Numeric text is also shortened for display; its original type and literal
% remain part of the fingerprint and are not converted for fitting.
textual=oceInversionConditionId(keys,struct('strain_percent',"3.442622950819671"));
verifyNotEmpty(testCase,regexp(char(textual),'^Strain_3_44pct_[0-9a-f]{8}$','once'));
verifyNotEqual(testCase,textual,first);
% Scientific-notation text is numerically 34.426..., not 3.4426%.
scientific=oceInversionConditionId(keys, ...
    struct('strain_percent',"3.44262295081967196e+01"));
verifyEqual(testCase,scientific,"Strain_34_43pct_3f36dc51");
asDouble=oceInversionConditionId(keys, ...
    struct('strain_percent',34.42622950819672));
verifyTrue(testCase,startsWith(asDouble,"Strain_34_43pct_"));
verifyNotEqual(testCase,asDouble,scientific);
verifyTrue(testCase,startsWith(oceInversionConditionId(keys, ...
    struct('strain_percent',0)),"Strain_0pct_"));
verifyTrue(testCase,startsWith(oceInversionConditionId(keys, ...
    struct('strain_percent',20)),"Strain_20pct_"));
verifyTrue(testCase,startsWith(oceInversionConditionId(keys, ...
    struct('strain_percent',10.5)),"Strain_10_5pct_"));
verifyError(testCase,@()oceInversionConditionId(keys,struct('other',"1")), ...
    'lamb:study:ConditionIdentity');
end

function testDefaultPathsAndRepeatResolution(testCase)
root=tempname;mkdir(root);cleanup=onCleanup(@()rmdir(root,'s'));
study=baseCase(root,"Stretch_1p00000");
one=resolveOceInversionPaths(study,"RayleighLamb");
verifyEqual(testCase,one.summaryFile,fullfile(root,"Results","Stretch_1p00000","summary.mat"));
verifyEqual(testCase,one.resultFile,fullfile(root,"Results","Stretch_1p00000", ...
    "Inversions","RayleighLamb","Pulse_320.01us_initial_axis1_left","inversion.mat"));
% Changing only subexperiment must not retain a stale auto-computed path.
one.subexperimentId="Stretch_1p10000";
two=resolveOceInversionPaths(one,"RayleighLamb");
verifyEqual(testCase,two.summaryFile,fullfile(root,"Results","Stretch_1p10000","summary.mat"));
verifySubstring(testCase,two.resultFile,"Stretch_1p10000");
verifyTrue(testCase,contains(two.resultFile,fullfile("Inversions","RayleighLamb")));
end

function testSingleAndBatchShareExternalInversionLayout(testCase)
parent=tempname;mkdir(parent);cleanup=onCleanup(@()rmdir(parent,'s'));
container=fullfile(parent,"MyResearchData");mkdir(container);
experimentsRoot=fullfile(container,"OCE_Experiments");mkdir(experimentsRoot);
root=fullfile(experimentsRoot,"Experiment_A");mkdir(root);
caseStudy=baseCase(root,"Stretch_1p00000");
single=resolveOceInversionPaths(caseStudy,"AEAlphaGamma");
verifyEqual(testCase,single.resolvedOutputBase,"inversionsRoot");
verifyEqual(testCase,single.summaryFile, ...
    fullfile(root,"Results","Stretch_1p00000","summary.mat"));
% Changing the experiment must recompute the default output root.
other=fullfile(parent,"Other","OCE_Experiments","Experiment_B.v2");mkdir(other);
moved=single;moved.experimentRoot=string(other);
moved=resolveOceInversionPaths(moved,"AEAlphaGamma");
verifyEqual(testCase,moved.resultFile,fullfile(parent,"Other", ...
    "OCE_Inversions","Experiment_B.v2","Stretch_1p00000","AEAlphaGamma", ...
    "Pulse_320.01us_initial_axis1_left","inversion.mat"));

plan=struct('experimentRoot',string(root),'oceRepositoryRoot',"unused", ...
    'cases',caseStudy,'execute',false);
for family=["RayleighLamb","AEAlphaGamma"]
    batch=runOceInversionBatch(plan,family);
    expected=fullfile(container,"OCE_Inversions","Experiment_A", ...
        "Stretch_1p00000",family, ...
        "Pulse_320.01us_initial_axis1_left","inversion.mat");
    verifyEqual(testCase,batch.report.resultFile(1),string(expected));
    verifyEqual(testCase,batch.cases{1}.resolvedOutputBase,"inversionsRoot");
    single=resolveOceInversionPaths(caseStudy,family);
    verifyEqual(testCase,single.resultFile,string(expected));
    verifyFalse(testCase,isfolder(fullfile(container,"OCE_Inversions")), ...
        'Dry-run must not create inversion directories.');
end
% Never infer a default from an experiment outside OCE_Experiments.
standalone=fullfile(parent,"StandaloneExperiment");mkdir(standalone);
nonstandard=plan;nonstandard.experimentRoot=string(standalone);
verifyError(testCase,@()runOceInversionBatch(nonstandard,"AEAlphaGamma"), ...
    'lamb:batch:InversionsRoot');
nonstandard.inversionsRoot=fullfile(parent,"Reviewed_Inversions");
explicit=runOceInversionBatch(nonstandard,"AEAlphaGamma");
verifyEqual(testCase,explicit.report.resultFile(1),string(fullfile( ...
    parent,"Reviewed_Inversions","StandaloneExperiment","Stretch_1p00000", ...
    "AEAlphaGamma","Pulse_320.01us_initial_axis1_left","inversion.mat")));
% A supplied root changes only output storage; OCE inputs stay unchanged.
plan.inversionsRoot=fullfile(parent,"Reviewed_Inversions");
plan.cases.outputTag="band_1";
custom=runOceInversionBatch(plan,"AEAlphaGamma");
verifyEqual(testCase,custom.cases{1}.summaryFile, ...
    fullfile(root,"Results","Stretch_1p00000","summary.mat"));
verifyEqual(testCase,custom.report.resultFile(1),string(fullfile( ...
    parent,"Reviewed_Inversions","Experiment_A", ...
    "Stretch_1p00000","AEAlphaGamma","band_1","inversion.mat")));

plan.cases.outputRelativeFolder=fullfile("Experiment_A","reviewed","AEAlphaGamma","custom");
overridden=runOceInversionBatch(plan,"AEAlphaGamma");
verifyEqual(testCase,overridden.report.resultFile(1),string(fullfile( ...
    parent,"Reviewed_Inversions","Experiment_A","reviewed", ...
    "AEAlphaGamma","custom","inversion.mat")));
plan.cases.outputRelativeFolder="../unsafe";
verifyError(testCase,@()runOceInversionBatch(plan,"AEAlphaGamma"), ...
    'lamb:study:UnsafeOutputPath');

plan.inversionsRoot="relative/path";
verifyError(testCase,@()runOceInversionBatch(plan,"AEAlphaGamma"), ...
    'lamb:study:InversionsRoot');
end

function testExplicitRelativeOverridesAndUnsafePaths(testCase)
root=tempname;mkdir(root);cleanup=onCleanup(@()rmdir(root,'s'));
study=baseCase(root,"Stretch_1p00000");
study.summaryRelativeFile=fullfile("Results","Reviewed","summary.mat");
study.outputRelativeFolder=fullfile("Studies","agent01","AEAlphaGamma");
one=resolveOceInversionPaths(study,"AEAlphaGamma");
verifyEqual(testCase,one.summaryFile,fullfile(root,study.summaryRelativeFile));
verifyEqual(testCase,one.resultFile,fullfile(root,study.outputRelativeFolder,"inversion.mat"));
for unsafe=["../outside","C:/outside","/outside","a/../b"]
    bad=study;bad.outputRelativeFolder=unsafe;
    verifyError(testCase,@()resolveOceInversionPaths(bad,"AEAlphaGamma"), ...
        'lamb:study:UnsafeOutputPath');
end
end

function testReadOnlyBatchPlansAndCollisionPreflight(testCase)
root=tempname;mkdir(root);cleanup=onCleanup(@()rmdir(root,'s'));
c=baseCase(root,"Stretch_1p00000");
plan=struct('experimentRoot',string(root),'oceRepositoryRoot',"unused_in_dry_run", ...
    'cases',c,'execute',false, ...
    'inversionsRoot',fullfile(root,"DryRun_Inversions"));
report=runOceInversionBatch(plan,"RayleighLamb");
verifyFalse(testCase,report.executed);
verifyEqual(testCase,report.report.status,"planned");
verifyFalse(testCase,isfolder(fileparts(report.report.resultFile(1))));
plan.cases=repmat(c,2,1);
verifyError(testCase,@()runOceInversionBatch(plan,"RayleighLamb"), ...
    'lamb:batch:DuplicateOutput');
plan.cases(2).outputTag="second_review";
report=runOceInversionBatch(plan,"RayleighLamb");
verifyEqual(testCase,height(report.report),2);
verifyEqual(testCase,numel(unique(report.report.resultFile)),2);
alphaGamma=runOceInversionBatch(plan,"AEAlphaGamma");
verifyTrue(testCase,all(contains(alphaGamma.report.resultFile,"AEAlphaGamma")));
end

function testLegacyRelativeSummarySurvivesBatchExecutionResolution(testCase)
root=tempname;mkdir(root);cleanup=onCleanup(@()rmdir(root,'s'));
c=baseCase(root,"Stretch_1p00000");
c.summaryFile=fullfile("Results","Reviewed","alternative_summary.mat");
plan=struct('experimentRoot',string(root),'oceRepositoryRoot',"unused", ...
    'cases',c,'execute',false, ...
    'inversionsRoot',fullfile(root,"DryRun_Inversions"));
reviewed=runOceInversionBatch(plan,"RayleighLamb");
first=reviewed.cases{1};
verifyEqual(testCase,string(first.resolvedSummaryRelativeFile),string(c.summaryFile));
reused=resolveOceInversionPaths(first,"RayleighLamb");
verifyEqual(testCase,reused.summaryFile,first.summaryFile);
verifyEqual(testCase,string(reused.resolvedSummaryRelativeFile),string(c.summaryFile));
first.subexperimentId="Stretch_1p10000";
changed=resolveOceInversionPaths(first,"RayleighLamb");
verifyEqual(testCase,changed.summaryFile, ...
    fullfile(root,"Results","Stretch_1p10000","summary.mat"));
end

function testFingerprintOnlySkipsGitAndPreservesFinalRecord(testCase)
root=tempname;mkdir(root);oldPath=path;
cleanup=onCleanup(@()cleanupProvenanceFixture(oldPath,root));
oceFolder=fullfile(root,'oce','src','+oce','+results');mkdir(oceFolder);
writeFixtureFunction(fullfile(oceFolder,'recoverSummaryObservations.m'), ...
    ["function value=recoverSummaryObservations(varargin)","value=[];","end"]);
writeFixtureFunction(fullfile(root,'system.m'),[ ...
    "function [status,output]=system(command)", ...
    "fid=fopen(fullfile(fileparts(mfilename('fullpath')),'git-queries.txt'),'a');", ...
    "closeFile=onCleanup(@()fclose(fid));", ...
    "fprintf(fid,'%s\n',command);", ...
    "status=0;output='';", ...
    "if endsWith(string(command),'rev-parse HEAD'),output=[repmat('a',1,40) newline];end", ...
    "end"]);
first=fullfile(root,'first.txt');second=fullfile(root,'second.txt');
writeFixtureFunction(first,"abc");writeFixtureFunction(second,"xyz");
queryLog=fullfile(root,'git-queries.txt');
fid=fopen(queryLog,'w');fclose(fid);
addpath(root,fullfile(root,'oce','src'),'-begin');
projectRoot=fileparts(fileparts(fileparts(fileparts(mfilename('fullpath')))));
files=[string(first);string(second);string(first)];
summary=oceInversionProvenance(first,projectRoot,false);
before=oceInversionProvenance(files,projectRoot,false);
verifyEmpty(testCase,fileread(queryLog));
verifyEqual(testCase,fieldnames(before),{'inputFiles'});
verifyEqual(testCase,before.inputFiles.path,[string(first);string(second)]);
verifyEqual(testCase,summary.inputFiles,before.inputFiles(1,:));
final=oceInversionProvenance(files,projectRoot);
queries=string(fileread(queryLog));
commands=splitlines(queries);commands(commands=="")=[];
verifyEqual(testCase,numel(commands),4);
verifyEqual(testCase,nnz(endsWith(commands,'rev-parse HEAD')),2);
verifyEqual(testCase,nnz(endsWith(commands, ...
    'status --porcelain=v1 --untracked-files=all')),2);
verifyEqual(testCase,final.inputFiles,before.inputFiles);
verifyEqual(testCase,fieldnames(final),{'matlabVersion';'matlabRelease'; ...
    'code';'inputFiles';'provenanceScope';'historicalProcessingContentVerified'});
verifyEqual(testCase,final.code.Lamb.commit,string(repmat('a',1,40)));
verifyEqual(testCase,final.code.OCE.commit,final.code.Lamb.commit);
verifyTrue(testCase,final.code.Lamb.available&&final.code.OCE.available);
% Equal-length changes must still invalidate the pre-inversion fingerprint.
writeFixtureFunction(first,"abd");
changed=oceInversionProvenance(files,projectRoot,false);
verifyEqual(testCase,string(fileread(queryLog)),queries);
verifyEqual(testCase,changed.inputFiles.bytes,before.inputFiles.bytes);
verifyNotEqual(testCase,changed.inputFiles.sha256,before.inputFiles.sha256);
for family=["RayleighLamb","AEAlphaGamma"]
    study=struct('saveResult',true,'resultFile',fullfile(root,family+".mat"));
    inputs=struct('inputHashes',before.inputFiles);
    verifyError(testCase,@()persistOceInversionStudy(study,inputs, ...
        struct(),struct(),struct(),false,projectRoot,family), ...
        'lamb:study:InputsChanged');
    verifyFalse(testCase,isfile(study.resultFile));
end
end

function cleanupProvenanceFixture(oldPath,root)
path(oldPath);
rmdir(root,'s');
end

function testPortableInversionManifestAndUntouchedNativePayload(testCase)
root=tempname;mkdir(root);cleanup=onCleanup(@()rmdir(root,'s'));
source=fullfile(root,"Results","Stretch_1p00000","summary.mat");
mkdir(fileparts(source));values=(1:5)';save(source,'values');
projectRoot=fileparts(fileparts(fileparts(fileparts(mfilename('fullpath')))));
hashes=oceInversionProvenance(source,projectRoot);
study=resolveOceInversionPaths(baseCase(root,"Stretch_1p00000"),"AEAlphaGamma");
study.saveResult=true;study.showFigure=false;
inputs=struct('inputHashes',hashes.inputFiles,'assembly', ...
    struct('experimental',struct('frequency_Hz',1000,'Cp_mps',3, ...
    'validMask',true),'sourceResultFiles',string(source)), ...
    'observationReview',table(),'frequencySelectionMapping',table(), ...
    'graphicSamplingMapping',table());
nativeResult=struct('experimental',inputs.assembly.experimental, ...
    'sourceReference',string(source));
physical=struct('density_kgpm3',1050,'thickness_m',.0005);
review=struct('modelBranch',"A0", ...
    'modelAssumptionsJustification',"Synthetic A0 review");
study.fullBandReviewed=true;
record=persistOceInversionStudy(study,inputs,nativeResult,physical, ...
    review,false,projectRoot,"AEAlphaGamma");
verifyEqual(testCase,replace(record.inputFiles.path,char(92),"/"), ...
    "Results/Stretch_1p00000/summary.mat");
verifyEqual(testCase,record.pathBase,"experimentRoot");
verifyTrue(testCase,record.selection.fullBandReviewed);
% A second invocation must reuse the saved MAT without changing its bytes.
original=load(study.resultFile,'studyRecord','nativeResult');
savedTime=dir(study.resultFile);
reusedRecord=persistOceInversionStudy(study,inputs,nativeResult,physical, ...
    review,true,projectRoot,"AEAlphaGamma");
verifyEqual(testCase,reusedRecord,record);
verifyEqual(testCase,load(study.resultFile,'studyRecord','nativeResult'),original);
verifyEqual(testCase,dir(study.resultFile).bytes,savedTime.bytes);
verifyError(testCase,@()persistOceInversionStudy(study,inputs,nativeResult,physical, ...
    review,false,projectRoot,"AEAlphaGamma"),'lamb:study:OutputExists');
changedNative=nativeResult;changedNative.unreviewedValue=42;
verifyError(testCase,@()persistOceInversionStudy(study,inputs,changedNative,physical, ...
    review,true,projectRoot,"AEAlphaGamma"),'lamb:study:HistoricalNativeMismatch');
% Native data are reusable, but new scientific claims cannot be attached to
% the original MAT or to a new figure pointing to that MAT.
changedReview=review;
changedReview.modelAssumptionsJustification="Different experimental hypothesis";
verifyError(testCase,@()persistOceInversionStudy(study,inputs,nativeResult,physical, ...
    changedReview,true,projectRoot,"AEAlphaGamma"), ...
    'lamb:study:ScientificReviewMismatch');
study.showFigure=true;
verifyError(testCase,@()renderOceInversionStudy(study,struct(), ...
    nativeResult,changedReview,"AEAlphaGamma"),'lamb:study:ScientificReviewMismatch');
verifyEqual(testCase,load(study.resultFile,'studyRecord','nativeResult'),original);
verifyEqual(testCase,dir(study.resultFile).bytes,savedTime.bytes);
% Different historic field names are accepted only when their meanings agree.
legacyReview=struct('modelBranch',"A0", ...
    'modelSupportReference',review.modelAssumptionsJustification);
assertOceInversionReviewMatch(legacyReview,review);
study.showFigure=false;
verifyFalse(testCase,isfield(record.selection,'experimentRoot'));
verifyFalse(testCase,isfield(record.code.Lamb,'root'));
verifyFalse(testCase,isfield(record.code.OCE,'root'));
saved=load(study.resultFile,'studyRecord','nativeResult');
verifyEqual(testCase,saved.studyRecord,record);
verifyEqual(testCase,saved.nativeResult,nativeResult);
% Simulate an archived selection schema without editing any experiment data.
studyRecord=saved.studyRecord;
sel=studyRecord.selection;
sel.mode=sel.excitationMode;sel=rmfield(sel,'excitationMode');
sel.frequencySelection=sel.fitFrequencySelection;
sel.frequency_Hz=sel.fitFrequency_Hz;
sel=rmfield(sel,{'fitFrequencySelection','fitFrequency_Hz'});
studyRecord.selection=sel;
save(study.resultFile,'studyRecord','-append');
adapted=persistOceInversionStudy(study,inputs,nativeResult,physical, ...
    review,true,projectRoot,"AEAlphaGamma");
verifyEqual(testCase,adapted.selection.excitationMode,record.selection.excitationMode);
verifyEqual(testCase,adapted.selection.fitFrequencySelection,record.selection.fitFrequencySelection);
verifyEqual(testCase,adapted.selection.fitFrequency_Hz,record.selection.fitFrequency_Hz);
archived=load(study.resultFile,'studyRecord');
verifyTrue(testCase,isfield(archived.studyRecord.selection,'mode'));
verifyFalse(testCase,isfield(archived.studyRecord.selection,'excitationMode'));
end

function testFailedSaveLeavesNoFinalOrStagingMat(testCase)
[args,study,folder,cleanup]=stagedSaveFixture(false); %#ok<ASGLU>
verifyError(testCase,@()persistOceInversionStudy(args{:}),'lamb:test:SaveFailed');
verifyFalse(testCase,isfile(study.resultFile));
verifyEmpty(testCase,dir(fullfile(folder,'*.mat')));
end

function testPublishRefusesDestinationCreatedAfterPreflight(testCase)
[args,study,folder,cleanup]=stagedSaveFixture(true); %#ok<ASGLU>
verifyError(testCase,@()persistOceInversionStudy(args{:}),'lamb:study:OutputExists');
% The competing result is untouched and no staging file remains.
verifyEqual(testCase,fileread(study.resultFile),'competing');
verifyEqual(testCase,string({dir(fullfile(folder,'*.mat')).name}),"inversion.mat");
end

function [args,study,folder,cleanup]=stagedSaveFixture(competing)
root=tempname;mkdir(root);oldPath=path;
cleanup=onCleanup(@()cleanupProvenanceFixture(oldPath,root));
source=fullfile(root,"Results","Stretch_1p00000","summary.mat");
mkdir(fileparts(source));values=(1:5)';save(source,'values');
projectRoot=fileparts(fileparts(fileparts(fileparts(mfilename('fullpath')))));
hashes=oceInversionProvenance(source,projectRoot);
study=resolveOceInversionPaths(baseCase(root,"Stretch_1p00000"),"AEAlphaGamma");
study.saveResult=true;study.showFigure=false;study.fullBandReviewed=true;
folder=fileparts(study.resultFile);
experimental=struct('frequency_Hz',1000,'Cp_mps',3,'validMask',true);
inputs=struct('inputHashes',hashes.inputFiles,'assembly', ...
    struct('experimental',experimental,'sourceResultFiles',string(source)), ...
    'observationReview',table(),'frequencySelectionMapping',table(), ...
    'graphicSamplingMapping',table());
nativeResult=struct('experimental',experimental,'sourceReference',string(source));
review=struct('modelBranch',"A0",'modelAssumptionsJustification',"Synthetic");
args={study,inputs,nativeResult,struct('density_kgpm3',1050,'thickness_m',.0005), ...
    review,false,projectRoot,"AEAlphaGamma"};
if competing
    mkdir(folder);shadowSave(root,study.resultFile);
else
    shadowSave(root,"");
end
end

function shadowSave(root,competingFile)
% The double writes partial bytes to its target and fails. With COMPETINGFILE it
% instead creates that file while the save is in progress, then succeeds.
mock=fullfile(root,'mock');mkdir(mock);
writeFixtureFunction(fullfile(mock,'save.m'),[ ...
    "function save(varargin)", ...
    "race=fullfile(fileparts(mfilename('fullpath')),'race.txt');", ...
    "if isfile(race)", ...
    "    fid=fopen(strtrim(fileread(race)),'w');fwrite(fid,'competing');fclose(fid);", ...
    "end", ...
    "fid=fopen(varargin{1},'w');fwrite(fid,'partial');fclose(fid);", ...
    "if ~isfile(race),error('lamb:test:SaveFailed','Injected save failure.');end", ...
    "end"]);
if competingFile~=""
    writeFixtureFunction(fullfile(mock,'race.txt'),string(competingFile));
end
addpath(mock,'-begin');
end

function testCompressedPersistenceAndHistoricalReuse(testCase)
for mode=["QH","Pulse"]
    checkCompressedPersistence(testCase,mode);
end
end

function checkCompressedPersistence(testCase,mode)
[root,oceRoot,cases,cleanup]=sharedRecoveryFixture(mode); %#ok<ASGLU>
projectRoot=fileparts(fileparts(fileparts(fileparts(mfilename('fullpath')))));
for family=["AEAlphaGamma","RayleighLamb"]
    c=cases(1);c.saveResult=true;
    c.existingNativeResult=[];c.existingAssembly=[];
    first=executeOceInversionStudy(c,family,oceRoot);
    file=first.study.resultFile;payload=load(file);
    verifyEqual(testCase,payload.nativeResult,first.nativeResult);
    verifyEqual(testCase,payload.assembly,first.assembly);
    verifyEqual(testCase,payload.observationReview,first.observationReview);
    verifyEqual(testCase,payload.review,first.review);
    verifyEqual(testCase,payload.studyRecord,first.studyRecord);
    fid=fopen(file,'rb');bytes=fread(fid,inf,'*uint8');fclose(fid);
    verifyTrue(testCase,startsWith(string(char(bytes(1:19)')),"MATLAB 5.0 MAT-file"));
    % Use the same complete payload to exercise historical HDF5 persistence.
    legacyFile=fullfile(root,family+"_historical.mat");
    save(legacyFile,'-struct','payload','-v7.3');
    verifyEqual(testCase,load(legacyFile),payload);
    first.study.reuseOnly=true;
    inputs=prepareOceInversionObservations(first.study);
    for candidate=[string(file),string(legacyFile)]
        fid=fopen(candidate,'rb');before=fread(fid,inf,'*uint8');fclose(fid);
        study=first.study;study.resultFile=candidate;study.reuseOnly=true;
        [native,reused]=fitOceInversionNative(study,first.assembly, ...
            first.experimental,first.physics,first.review,inputs.sourceResultFiles,family);
        verifyTrue(testCase,reused);
        verifyEqual(testCase,native,first.nativeResult);
        record=persistOceInversionStudy(study,inputs,native,first.physics, ...
            first.review,reused,projectRoot,family);
        verifyEqual(testCase,record,first.studyRecord);
        fid=fopen(candidate,'rb');after=fread(fid,inf,'*uint8');fclose(fid);
        verifyEqual(testCase,after,before);
        changed=first.experimental;changed.Cp_mps(1)=changed.Cp_mps(1)+1;
        verifyError(testCase,@()fitOceInversionNative(study,first.assembly, ...
            changed,first.physics,first.review,inputs.sourceResultFiles,family), ...
            'lamb:study:RequestMismatch');
    end
end
end


function testFailedBatchPersistsReviewedCaseWithoutMachinePaths(testCase)
root=tempname;mkdir(root);cleanup=onCleanup(@()rmdir(root,'s'));
c=baseCase(root,"Stretch_1p00000");
c.condition=struct('strain_percent',0);
c.physical=struct('density_kgpm3',1050,'thickness_m',.0005);
plan=struct('experimentRoot',string(root), ...
    'oceRepositoryRoot',"missing_OCE_checkout",'cases',c, ...
    'execute',true,'exportFigure',false,'saveResult',true, ...
    'continueOnError',true,'inversionsRoot',fullfile(root,'OCE_Inversions'));
report=runOceInversionBatch(plan,"AEAlphaGamma");
verifyEqual(testCase,report.report.status,"failed");
verifyTrue(testCase,isfile(report.report.failureRecordFile));
saved=load(report.report.failureRecordFile,'failureRecord');
verifyEqual(testCase,saved.failureRecord.errorId,"lamb:study:OceRepository");
verifyEqual(testCase,saved.failureRecord.nativeResultBase,"inversionsRoot");
verifyFalse(testCase,isfield(saved.failureRecord.request,'inversionsRoot'));
verifyEqual(testCase,saved.failureRecord.request.fitFrequency_Hz,c.fitFrequency_Hz);
verifyFalse(testCase,isfield(saved.failureRecord.request,'experimentRoot'));
verifyFalse(testCase,contains(string(saved.failureRecord.errorMessage),string(root)));
verifyError(testCase,@()runOceInversionBatch(plan,"AEAlphaGamma"), ...
    'lamb:study:OutputExists');
end

function testFailureRecordNeverReplacesOrLeavesPartialFile(testCase)
for competing=[false true]
    checkFailureRecordPublication(testCase,competing);
end
end

function checkFailureRecordPublication(testCase,competing)
root=tempname;mkdir(root);oldPath=path;
cleanup=onCleanup(@()cleanupProvenanceFixture(oldPath,root)); %#ok<NASGU>
c=baseCase(root,"Stretch_1p00000");
plan=struct('experimentRoot',string(root), ...
    'oceRepositoryRoot',"missing_OCE_checkout",'cases',c, ...
    'execute',false,'exportFigure',false,'saveResult',true, ...
    'continueOnError',true,'inversionsRoot',fullfile(root,'OCE_Inversions'));
preview=runOceInversionBatch(plan,"AEAlphaGamma");
folder=preview.cases{1}.figureFolder;
record=fullfile(folder,"inversion_failure.mat");
if competing
    shadowSave(root,record);
else
    shadowSave(root,"");
end
plan.execute=true;
batch=verifyWarning(testCase,@()runOceInversionBatch(plan,"AEAlphaGamma"), ...
    'lamb:batch:FailurePersistence');
verifyEqual(testCase,batch.report.status,"failed");
verifyEqual(testCase,batch.report.failureRecordFile,"");
if competing
    verifyEqual(testCase,fileread(record),'competing');
    verifyEqual(testCase,string({dir(fullfile(folder,'*.mat')).name}), ...
        "inversion_failure.mat");
else
    verifyFalse(testCase,isfile(record));
    verifyEmpty(testCase,dir(fullfile(folder,'*.mat')));
end
end

function testUnreviewedAllFrequenciesAreNotAutomated(testCase)
root=tempname;mkdir(root);cleanup=onCleanup(@()rmdir(root,'s'));
c=baseCase(root,"Stretch_1p00000");
c.fitFrequencySelection="all";c.fitFrequency_Hz=[];
plan=struct('experimentRoot',string(root),'oceRepositoryRoot',"unused", ...
    'cases',c,'execute',false, ...
    'inversionsRoot',fullfile(root,"DryRun_Inversions"));
verifyError(testCase,@()runOceInversionBatch(plan,"RayleighLamb"), ...
    'lamb:batch:BandReview');
plan.cases.fullBandReviewed=true;
planned=runOceInversionBatch(plan,"RayleighLamb");
verifyEqual(testCase,planned.report.status,"planned");
end

function testRlSharedFitDoesNotRequireAlphaGammaOptions(testCase)
p=lamb.models.rayleigh_lamb.rlDefaultParams();
study=struct('existingNativeResult',[],'existingAssembly',[], ...
    'resultFile',string(tempname)+".mat",'reuseOnly',true,'excitationMode',"Pulse", ...
    'estimator',"kf_ridge");
config=struct('branchName',"A0",'freeParams',"mu", ...
    'fixedParams',struct('rho',p.rho,'thickness',p.thickness,'nu',p.nu), ...
    'initialGuess',struct('mu',p.mu),'bounds',struct('mu',[20e3 200e3]));
experimental=struct('frequency_Hz',[1000;2000], ...
    'Cp_mps',[3;4],'validMask',true(2,1));
assembly=struct('experimental',experimental);
verifyError(testCase,@()fitOceInversionNative(study,assembly, ...
    experimental,config,struct(),strings(0,1),"RayleighLamb"), ...
    'lamb:study:RequestMismatch');
end

function testRlReviewIsRepeatableWithoutDerivedInputFields(testCase)
p=lamb.models.rayleigh_lamb.rlDefaultParams();
source=baseCase("unused","synthetic");
source.thicknessPolicy="oce_directional_per_acquisition";
source.fitConfig=struct('branchName',"A0",'freeParams',"mu_Pa", ...
    'fixedParams',struct('density_kgpm3',p.rho,'thickness_m',NaN,'poisson_ratio',p.nu), ...
    'initialGuess',struct('mu_Pa',p.mu),'bounds',struct('mu_Pa',[20e3 200e3]));
source.review=struct('thicknessSource',"OCE recorded", ...
    'thicknessJustification',"Reviewed geometry", ...
    'densitySource',"Synthetic", ...
    'fitParameterJustification',"Synthetic", ...
    'modelAssumptionsJustification',"Reviewed A0 hypothesis");
data=struct('frequency_Hz',[1000;2000], ...
    'Cp_mps',[3;4],'validMask',true(2,1));
assembly=struct('experimental',data,'measuredThickness_m',[.0005;.0006]);
obs=table([1;2],'VariableNames',{'sourceIndex'});
[experimental,physics,review]=reviewOceInversionPhysics(source,assembly,obs,"RayleighLamb");
source.fitConfig=physics; % Mirrors the manual section but retains editable review.
[second,physicalAgain,reviewAgain]=reviewOceInversionPhysics(source,assembly,obs,"RayleighLamb");
verifyEqual(testCase,second,experimental);
verifyEqual(testCase,physicalAgain,physics);
verifyEqual(testCase,reviewAgain,review);
verifyEqual(testCase,review.modelBranch,"A0");
end

function testPulseGraphicSelectionUsesSourceRowsNotSharedHz(testCase)
% Two acquisitions share 1000 Hz but have different original-bin grids.
observed=table([1;1;2;2],[1;2;1;2],[1000;2000;1000;2500], ...
    logical([1;0;1;1]), ...
    'VariableNames',{'sourceIndex','sourceBinIndex','frequency_Hz','validMask'});
mapping=table([1;2],[1;2],[1000;2500], ...
    'VariableNames',{'sourceIndex','sourceBinIndex','observedFrequency_Hz'});
before=observed;
selected=oceInversionGraphicRows(observed,mapping,height(observed));
verifyEqual(testCase,selected,logical([1;0;0;1]));
verifyEqual(testCase,observed,before);
verifyEqual(testCase,observed.validMask,before.validMask);
verifyError(testCase,@()oceInversionGraphicRows(observed,mapping,5), ...
    'lamb:study:GraphicMapping');
verifyError(testCase,@()oceInversionGraphicRows(observed, ...
    mapping(:,{'sourceIndex'}),height(observed)), ...
    'lamb:study:GraphicMapping');
end

function testNativeAlphaGammaReuseNeedsExactObservations(testCase)
root=tempname;mkdir(root);cleanup=onCleanup(@()rmdir(root,'s'));
physical=struct('density_kgpm3',1050,'thickness_m',.001);
params=physical;params.alpha_Pa=300000;params.gamma_Pa=150000;
frequencies=[1000;2000;3000;4000];
model=lamb.models.acoustoelastic_alpha_gamma.aeAlphaGammaSolveDispersion(frequencies,params);
experimental=struct('frequency_Hz',frequencies, ...
    'Cp_mps',model.phaseVelocity_mps,'validMask',true(4,1), ...
    'conditionId',"reviewed",'directionId',"axis1:left");
nativeResult=lamb.fitting.acoustoelastic_alpha_gamma.aeAlphaGammaFitDispersion(experimental,physical);
assembly=struct('experimental',experimental, ...
    'sourceResultFiles',"synthetic/PhaseSpeed.mat");
filename=fullfile(root,'inversion.mat');
save(filename,'nativeResult','assembly');
study=struct('existingNativeResult',[],'existingAssembly',[], ...
    'resultFile',string(filename),'reuseOnly',true, ...
    'excitationMode',"Pulse",'fitOptions',struct());
[out,reused]=fitOceInversionNative(study,assembly,experimental,physical, ...
    struct(),"synthetic/PhaseSpeed.mat","AEAlphaGamma");
verifyTrue(testCase,reused);
verifyEqual(testCase,out,nativeResult);
changed=experimental;changed.validMask(1)=false;
verifyError(testCase,@()fitOceInversionNative(study,assembly,changed,physical, ...
    struct(),"synthetic/PhaseSpeed.mat","AEAlphaGamma"),'lamb:study:RequestMismatch');
end

function testBatchReuseDoesNotOverwriteSavedResult(testCase)
[root,oceRoot,cleanup]=presentationFailureFixture(); %#ok<ASGLU>
externalRoot=string(root)+"_batch_outputs";
mkdir(externalRoot);
externalCleanup=onCleanup(@()rmdir(externalRoot,'s')); %#ok<NASGU>
c=baseCase(root,"Stretch_1p00000");
c.excitationMode="QH";c.period_us="";
c.conditionId="reuse_saved";c.physical=struct('density_kgpm3',1050,'thickness_m',.0005);
c.review=struct();
plan=struct('experimentRoot',string(root),'oceRepositoryRoot',string(oceRoot), ...
    'cases',c,'execute',true,'exportFigure',false,'saveResult',true, ...
    'continueOnError',false,'reuseOnly',false, ...
    'inversionsRoot',externalRoot);
plan.reuseOnly=true;
verifyError(testCase,@()runOceInversionBatch(plan,"AEAlphaGamma"), ...
    'lamb:study:MissingReuseResult');
preview=resolveOceInversionPaths(c,"AEAlphaGamma");
verifyFalse(testCase,isfile(fullfile(preview.figureFolder,"inversion_failure.mat")));
plan.reuseOnly=false;
first=runOceInversionBatch(plan,"AEAlphaGamma");
verifyEqual(testCase,first.report.status,"completed");
file=first.report.resultFile(1);
verifyFalse(testCase,startsWith(file,string(root)+filesep), ...
    'Batch MAT must be saved outside the source experiment.');
fid=fopen(file,'rb');before=fread(fid,inf,'*uint8');fclose(fid);
plan.reuseOnly=true;
second=runOceInversionBatch(plan,"AEAlphaGamma");
fid=fopen(file,'rb');after=fread(fid,inf,'*uint8');fclose(fid);
verifyEqual(testCase,second.report.status,"completed");
verifyTrue(testCase,second.results{1}.reusedResult);
verifyEqual(testCase,after,before);
verifyEqual(testCase,second.results{1}.studyRecord,first.results{1}.studyRecord);
verifyEqual(testCase,first.results{1}.studyRecord.selection.outputBase, ...
    "inversionsRoot");
verifyFalse(testCase,isfield(first.results{1}.studyRecord.selection,'inversionsRoot'));
% A case archived under the earlier folder name is reused there, unchanged,
% while new products go to the current family folder.
currentFolder=fileparts(char(file));
archivedFolder=strrep(currentFolder,[filesep 'AEAlphaGamma' filesep],[filesep 'Plate' filesep]);
mkdir(fileparts(archivedFolder));movefile(currentFolder,archivedFolder);
third=runOceInversionBatch(plan,"AEAlphaGamma");
archivedFile=fullfile(archivedFolder,'inversion.mat');
fid=fopen(archivedFile,'rb');archived=fread(fid,inf,'*uint8');fclose(fid);
verifyEqual(testCase,third.report.status,"completed");
verifyTrue(testCase,third.results{1}.reusedResult);
verifyEqual(testCase,third.report.resultFile,string(archivedFile));
verifyEqual(testCase,archived,before);
verifyEqual(testCase,string(third.cases{1}.figureFolder),string(currentFolder));
verifyFalse(testCase,isfolder(currentFolder));
plan.reuseOnly=false;
verifyError(testCase,@()runOceInversionBatch(plan,"AEAlphaGamma"),'lamb:study:OutputExists');
% Two cases may not send figures to one folder, even with different MAT paths.
second=c;second.outputRelativeFolder=extractAfter(string(currentFolder),string(externalRoot)+filesep);
plan.cases=[setfield(c,'outputRelativeFolder',""),second]; %#ok<SFLD>
verifyError(testCase,@()runOceInversionBatch(plan,"AEAlphaGamma"),'lamb:batch:DuplicateOutput');
end

function testAlphaGammaUsesAllSelectedMeasuredThicknessRows(testCase)
source=baseCase("unused","Stretch_1p00000");
source.estimator="kf_ridge";
source.thicknessPolicy="oce_directional_per_acquisition";
source.physical=struct('density_kgpm3',1050,'thickness_m',NaN);
source.review=struct('thicknessSource',"", ...
    'thicknessJustification',"",'densitySource',"Reviewed density", ...
    'modelAssumptionsJustification',"Exploratory A0 assumption");
data=struct('frequency_Hz',[1000;2000;3000;4000], ...
    'Cp_mps',[3;4;5;6],'validMask',logical([1;1;0;1]), ...
    'conditionId',"state1",'directionId',"axis1:left");
h=[.405;.406;NaN;.408]*1e-3;
assembly=struct('experimental',data,'measuredThickness_m',h);
obs=table([1;2;3;4],'VariableNames',{'sourceIndex'});
duplicate=source;duplicate.review.modelBranch="S0";
verifyError(testCase,@()reviewOceInversionPhysics(duplicate,assembly,obs,"AEAlphaGamma"), ...
    'lamb:study:DuplicatedReviewChoice');
duplicate=source;duplicate.review.thicknessPolicy="explicit_constant_current_thickness";
verifyError(testCase,@()reviewOceInversionPhysics(duplicate,assembly,obs,"AEAlphaGamma"), ...
    'lamb:study:DuplicatedReviewChoice');
[exp,physical,review]=reviewOceInversionPhysics(source,assembly,obs,"AEAlphaGamma");
% MATLAB Editor Section 4 can be run repeatedly with the same reviewed input.
[expAgain,physicalAgain,reviewAgain]=reviewOceInversionPhysics(source,assembly,obs,"AEAlphaGamma");
verifyEqual(testCase,expAgain,exp);
verifyEqual(testCase,physicalAgain,physical);
verifyEqual(testCase,reviewAgain,review);
verifyEqual(testCase,exp.observationThickness_m,h);
verifyEqual(testCase,physical.thickness_m,h(1));
verifyEqual(testCase,review.thicknessPolicy,"oce_directional_per_acquisition");
native=lamb.fitting.acoustoelastic_alpha_gamma.aeAlphaGammaFitDispersion( ...
    exp,physical);
verifyEqual(testCase,native.experimental.observationThickness_m,h);
verifyEqual(testCase,native.wavenumberThickness(data.validMask), ...
    pi*data.frequency_Hz(data.validMask).*h(data.validMask)./ ...
    data.Cp_mps(data.validMask),'RelTol',1e-12);
assembly.measuredThickness_m(2)=NaN;
verifyError(testCase,@()reviewOceInversionPhysics(source,assembly,obs,"AEAlphaGamma"), ...
    'lamb:study:MissingThickness');
end

function testReviewedAlphaGammaReferenceIsOneDirectionMatchedMeasurement(testCase)
source=baseCase("unused","Stretch_1p00000");
source.estimator="kf_ridge";
source.thicknessPolicy="oce_reference_acquisition";
source.thicknessReferenceSourceIndex=2;
source.physical=struct('density_kgpm3',1050,'thickness_m',NaN);
source.review=struct('thicknessSource',"", ...
    'thicknessJustification',"",'densitySource',"Reviewed density", ...
    'modelAssumptionsJustification',"Exploratory A0 assumption");
assembly=struct('experimental',struct('frequency_Hz',[1000;2000;3000], ...
    'Cp_mps',[3;4;5],'validMask',true(3,1), ...
    'conditionId',"state1",'directionId',"scan_axis_1:left"), ...
    'measuredThickness_m',[.405;.406;.407]*1e-3);
obs=table([1;2;3],'VariableNames',{'sourceIndex'});
[exp,physical,review]=reviewOceInversionPhysics(source,assembly,obs,"AEAlphaGamma");
verifyEqual(testCase,physical.thickness_m,assembly.measuredThickness_m(2));
verifyEqual(testCase,exp,assembly.experimental);
verifyEqual(testCase,review.thicknessPolicy,"explicit_constant_current_thickness");
verifySubstring(testCase,review.thicknessSource,"source index 2");
source.thicknessReferenceSourceIndex=4;
verifyError(testCase,@()reviewOceInversionPhysics(source,assembly,obs,"AEAlphaGamma"), ...
    'lamb:study:ThicknessReference');
end

function c=baseCase(root,sub)
c=struct('experimentRoot',string(root),'subexperimentId',string(sub), ...
    'excitationMode',"Pulse",'period_us',"320.01",'conditionId',"initial", ...
    'scanAxisIndex',1,'direction',"left",'summaryFile',"", ...
    'outputRelativeFolder',"",'outputTag',"", ...
    'fitFrequencySelection',"interval",'fitFrequency_Hz',[500 2000]);
end

function testWindowsTrailingDotAliasesAreRejected(testCase)
root=tempname;mkdir(root);cleanup=onCleanup(@()rmdir(root,'s'));
c=baseCase(root,"Stretch_1p00000");
c.outputTag="review.";
verifyError(testCase,@()resolveOceInversionPaths(c,"AEAlphaGamma"), ...
    'lamb:study:UnsafeOutputPath');
repository=fileparts(fileparts(fileparts(fileparts(mfilename('fullpath')))));
c.inversionsRoot=repository;c.outputTag="review";
verifyError(testCase,@()resolveOceInversionPaths(c,"AEAlphaGamma"),'lamb:study:InversionsRoot');
c=rmfield(c,'inversionsRoot');
c.outputTag="review";c.outputRelativeFolder="Results/review./AEAlphaGamma";
verifyError(testCase,@()resolveOceInversionPaths(c,"AEAlphaGamma"), ...
    'lamb:study:UnsafeOutputPath');
end

function testExportFailureRetainsFitAndContinuesBatch(testCase)
[root,oceRoot,cleanup]=presentationFailureFixture(); %#ok<ASGLU>
c=baseCase(root,"Stretch_1p00000");
c.excitationMode="QH";c.period_us="";
c.physical=struct('density_kgpm3',1050,'thickness_m',.0005);
c.review=struct();
c.condition=struct('strain_percent',0);
c.sampleId="fixture";
second=c;second.conditionId="next";
plan=struct('experimentRoot',string(root),'oceRepositoryRoot',string(oceRoot), ...
    'cases',[c,second],'execute',true,'exportFigure',true,'saveResult',true, ...
    'continueOnError',true, ...
    'inversionsRoot',fullfile(root,'OCE_Inversions'));
batch=runOceInversionBatch(plan,"AEAlphaGamma");
verifyEqual(testCase,batch.report.status,["partial";"completed"]);
verifyEqual(testCase,batch.report.selectedObservations,[2;2]);
verifyEqual(testCase,batch.report.nativeRMSE,[12;12]);
verifyEqual(testCase,{batch.results{1}.completedThrough,batch.results{2}.completedThrough}, ...
    {"persistence","presentation"});
verifyTrue(testCase,isfile(batch.report.resultFile(1)));
saved=load(batch.report.resultFile(1),'nativeResult');
verifyEqual(testCase,batch.results{1}.nativeResult,saved.nativeResult);
failure=load(batch.report.failureRecordFile(1),'failureRecord');
verifyEqual(testCase,failure.failureRecord.completedThrough,"persistence");
verifyEqual(testCase,failure.failureRecord.nativeResultBase,"inversionsRoot");
verifyEqual(testCase,failure.failureRecord.request.resolvedOutputBase,"inversionsRoot");
verifyEqual(testCase,failure.failureRecord.nativeResultRelativeFile, ...
    fullfile(batch.cases{1}.resolvedOutputRelativeFolder,"inversion.mat"));
verifyEqual(testCase,failure.failureRecord.errorId,"lamb:test:ExportFailure");
verifyError(testCase,@()runOceInversionBatch(plan,"AEAlphaGamma"), ...
    'lamb:study:OutputExists');
% The ordinary one-output API and stop-on-error batch still throw the error.
single=batch.cases{1};single.outputTag="single";
verifyError(testCase,@()executeOceInversionStudy(single,"AEAlphaGamma",oceRoot), ...
    'lamb:test:ExportFailure');
plan.cases=c;plan.cases.outputTag="stop";plan.continueOnError=false;
verifyError(testCase,@()runOceInversionBatch(plan,"AEAlphaGamma"), ...
    'lamb:test:ExportFailure');
end

function testBatchFiguresShareTheEnvelopeOfTheirOwnLimits(testCase)
[root,oceRoot,cleanup]=presentationFailureFixture(); %#ok<ASGLU>
c=baseCase(root,"Stretch_1p00000");c.excitationMode="QH";c.period_us="";
c.physical=struct('density_kgpm3',1050,'thickness_m',.0005);c.review=struct();
c.conditionId="next";third=c;third.conditionId="third";
late=c;late.conditionId="late";
plan=struct('experimentRoot',string(root),'oceRepositoryRoot',string(oceRoot), ...
    'cases',[late,c,third],'execute',true,'continueOnError',true, ...
    'inversionsRoot',fullfile(root,'OCE_Inversions'));
batch=runOceInversionBatch(plan,"AEAlphaGamma");
% A failed export does not change the scale of the other figures.
verifyEqual(testCase,batch.report.status,["partial";"completed";"completed"]);
verifySubstring(testCase,batch.report.message(1),"lamb:test:LateFailure");
for k=2:3
    verifyEqual(testCase,batch.results{k}.figureEvidence.displayLimits.PhaseSpeedLimits,[-3 5]);
    verifyTrue(testCase,batch.results{k}.figureEvidence.exported);
end
% No case can be drawn.
c.conditionId="initial";plan.cases=c;
batch=runOceInversionBatch(plan,"AEAlphaGamma");
verifyEqual(testCase,batch.report.status,"partial");
end

function testBatchRejectsAResultPublishedDuringItsRun(testCase)
[root,oceRoot,cleanup]=presentationFailureFixture(); %#ok<ASGLU>
c=baseCase(root,"Stretch_1p00000");c.excitationMode="QH";c.period_us="";
c.physical=struct('density_kgpm3',1050,'thickness_m',.0005);c.review=struct();
c.conditionId="next";c.duringFit=@()[];second=c;second.conditionId="third";
plan=struct('experimentRoot',string(root),'oceRepositoryRoot',string(oceRoot), ...
    'cases',[c,second],'execute',true,'exportFigure',false,'continueOnError',true, ...
    'inversionsRoot',fullfile(root,'OCE_Inversions'));
first=runOceInversionBatch(plan,"AEAlphaGamma");
verifyEqual(testCase,first.report.status,["completed";"completed"]);
% The second case is archived as Plate until the first fit publishes a newer MAT.
current=fileparts(char(first.report.resultFile(2)));
archived=strrep(current,[filesep 'AEAlphaGamma' filesep],[filesep 'Plate' filesep]);
mkdir(fileparts(archived));movefile(current,archived);
plan.reuseOnly=true;plan.cases(1).duringFit=@()copyfile(archived,current);
batch=runOceInversionBatch(plan,"AEAlphaGamma");
verifyEqual(testCase,batch.report.status,["completed";"failed"]);
verifySubstring(testCase,batch.report.message(2),"lamb:study:OutputChanged");
failure=load(batch.report.failureRecordFile(2),'failureRecord');
verifyEqual(testCase,failure.failureRecord.nativeResultRelativeFile,"");
end

function testPersistenceFailureRetainsNativeWithoutClaimingSavedMat(testCase)
[root,oceRoot,cleanup]=presentationFailureFixture(); %#ok<ASGLU>
c=baseCase(root,"Stretch_1p00000");c.excitationMode="QH";c.period_us="";
c.conditionId="persistence_failure";
c.physical=struct('density_kgpm3',1050,'thickness_m',.0005);
c.review=struct();
plan=struct('experimentRoot',string(root),'oceRepositoryRoot',string(oceRoot), ...
    'cases',c,'execute',true,'exportFigure',false,'saveResult',true, ...
    'continueOnError',true,'inversionsRoot',fullfile(root,'OCE_Inversions'));
batch=runOceInversionBatch(plan,"AEAlphaGamma");
verifyEqual(testCase,batch.report.status,"partial");
verifyEqual(testCase,batch.results{1}.completedThrough,"fit");
verifyEqual(testCase,batch.report.nativeRMSE,12);
verifyFalse(testCase,isfile(batch.report.resultFile));
saved=load(batch.report.failureRecordFile,'failureRecord');
verifyEqual(testCase,saved.failureRecord.completedThrough,"fit");
verifyEqual(testCase,saved.failureRecord.nativeResultRelativeFile,"");
verifyEqual(testCase,saved.failureRecord.errorId,"lamb:study:InputsChanged");
end

function testSharedRecoveryPreservesIndependentSelections(testCase)
for mode=["QH","Pulse"]
    checkSharedSelections(testCase,mode);
end
end

function checkSharedSelections(testCase,mode)
    [root,oceRoot,cases,cleanup]=sharedRecoveryFixture(mode); %#ok<ASGLU>
    for saveResult=[false true]
        recovery=[];
        for k=1:numel(cases)
            study=resolveOceInversionPaths(cases(k),"AEAlphaGamma");
            study.saveResult=saveResult;
            single=prepareOceInversionObservations(study);
            [shared,recovery]=prepareOceInversionObservations(study,recovery);
            verifyEqual(testCase,shared,single);
            [exp,physics]=reviewOceInversionPhysics(study,shared.assembly, ...
                shared.observationReview,"AEAlphaGamma");
            verifyEqual(testCase,exp.validMask,shared.assembly.experimental.validMask);
            if k==1,firstThickness=physics.thickness_m;end
        end
        verifyNotEqual(testCase,physics.thickness_m,firstThickness);
        verifyEqual(testCase,numel(recovery.observations),2);
        % A different summary replaces the sole entry; returning loads again.
        other=study;other.summaryFile=fullfile(root,'second-summary.mat');
        copyfile(study.summaryFile,other.summaryFile);
        [~,replacement]=prepareOceInversionObservations(other,recovery);
        verifyEqual(testCase,replacement.summaryFile,string(other.summaryFile));
        [~,replacement]=prepareOceInversionObservations(study,replacement);
        verifyEqual(testCase,replacement.summaryFile,string(study.summaryFile));
    end
end

function testFingerprintingStartsAfterOwnerAcceptsSourceReferences(testCase)
[root,~,cases,cleanup]=sharedRecoveryFixture("QH"); %#ok<ASGLU>
study=resolveOceInversionPaths(cases(1),"AEAlphaGamma");
saved=load(study.summaryFile,'experiment');
experiment=saved.experiment;
experiment.source.index.result_file(1)="NotResults/Stretch_1p00000/missing/PhaseSpeed.mat";
save(study.summaryFile,'experiment');

study.saveResult=true;
verifyError(testCase,@()prepareOceInversionObservations(study), ...
    'OCE:Results:InvalidSummarySource');
study.saveResult=false;
verifyError(testCase,@()prepareOceInversionObservations(study,[]), ...
    'OCE:Results:InvalidSummarySource');
verifyFalse(testCase,isfile(fullfile(root,'recovery-calls.txt')));
end

function testSharedRecoveryRejectsChangedBytesAndRecoveryRaces(testCase)
[root,oceRoot,cases,cleanup]=sharedRecoveryFixture("Pulse"); %#ok<ASGLU>
study=resolveOceInversionPaths(cases(1),"AEAlphaGamma");
[~,recovery]=prepareOceInversionObservations(study,[]);
% Cover summary, an acquisition outside this case, and canonical metadata.
for file=recovery.inputHashes.path'
    toggleLastByte(file);
    verifyError(testCase,@()prepareOceInversionObservations(study,recovery), ...
        'lamb:study:InputsChanged');
    toggleLastByte(file);
end
before=fileread(fullfile(root,'recovery-calls.txt'));
verifyEqual(testCase,count(string(before),"recover"),1);
% A source modified by the producer while recovering cannot seed a snapshot.
writeFixtureFunction(fullfile(root,'change-during-recovery.flag'),"change");
verifyError(testCase,@()prepareOceInversionObservations(study,[]), ...
    'lamb:study:InputsChanged');
end

function testBatchSharesRecoveryAcrossFamiliesAndStrictReuse(testCase)
[root,oceRoot,cases,cleanup]=sharedRecoveryFixture("Pulse"); %#ok<ASGLU>
plan=struct('experimentRoot',string(root),'oceRepositoryRoot',string(oceRoot), ...
    'cases',cases,'execute',true,'exportFigure',false,'saveResult',true, ...
    'continueOnError',false,'inversionsRoot',fullfile(root,'Outputs'));
[alphaGamma,recovery]=runOceInversionBatch(plan,"AEAlphaGamma");
[rl,recovery]=runOceInversionBatch(plan,"RayleighLamb",recovery);
verifyTrue(testCase,all(alphaGamma.report.status=="completed"));
verifyTrue(testCase,all(rl.report.status=="completed"));
verifyEqual(testCase,count(string(fileread(fullfile(root,'recovery-calls.txt'))),"recover"),1);
plan.reuseOnly=true;
for family=["AEAlphaGamma","RayleighLamb"]
    first=alphaGamma;if family=="RayleighLamb",first=rl;end
    original=cell(numel(cases),1);
    for k=1:numel(cases)
        fid=fopen(first.report.resultFile(k),'rb');
        original{k}=fread(fid,inf,'*uint8');fclose(fid);
    end
    [again,recovery]=runOceInversionBatch(plan,family,recovery);
    verifyTrue(testCase,all(again.report.status=="completed"));
    for k=1:numel(cases)
        verifyTrue(testCase,again.results{k}.reusedResult);
        verifyEqual(testCase,again.results{k}.nativeResult,first.results{k}.nativeResult);
        fid=fopen(first.report.resultFile(k),'rb');
        bytes=fread(fid,inf,'*uint8');fclose(fid);
        verifyEqual(testCase,bytes,original{k});
    end
end
verifyEqual(testCase,count(string(fileread(fullfile(root,'recovery-calls.txt'))),"recover"),1);
verifyFalse(testCase,isfield(alphaGamma,'recovery'));
end

function testMovedExperimentIsReusedOnlyWithIdenticalSources(testCase)
for mode=["QH","Pulse"]
    checkMovedExperimentReuse(testCase,mode);
end
end

function checkMovedExperimentReuse(testCase,mode)
[root,oceRoot,cases,cleanup]=sharedRecoveryFixture(mode); %#ok<ASGLU>
parent=tempname;mkdir(parent);parentCleanup=onCleanup(@()rmdir(parent,'s')); %#ok<NASGU>
families=["AEAlphaGamma","RayleighLamb"];
plan=struct('experimentRoot',string(root),'oceRepositoryRoot',string(oceRoot), ...
    'cases',cases(1),'execute',true,'exportFigure',false,'saveResult',true, ...
    'inversionsRoot',fullfile(string(root),"Outputs"));
for family=families
    first.(family)=runOceInversionBatch(plan,family);
end
[~,name,suffix]=fileparts(root);
moved=fullfile(string(parent),[name suffix]);copyfile(root,moved);
% The producer double stores absolute paths; the real producer resolves them.
file=fullfile(moved,"fixture-observations.mat");
saved=load(file);observations=saved.observations;
for k=1:numel(observations)
    observations(k).result_file=replace(observations(k).result_file,string(root),moved);
end
save(file,'observations');
sha256=@(file)oceInversionProvenance(file,"",false).inputFiles.sha256;
plan.experimentRoot=moved;plan.inversionsRoot=fullfile(moved,"Outputs");plan.reuseOnly=true;
for family=families
    plan.saveResult=true;
    again=runOceInversionBatch(plan,family);
    original=first.(family);file=again.report.resultFile;
    verifyTrue(testCase,startsWith(file,moved));
    verifyTrue(testCase,again.results{1}.reusedResult);
    verifyEqual(testCase,again.results{1}.nativeResult,original.results{1}.nativeResult);
    verifyEqual(testCase,again.results{1}.studyRecord,original.results{1}.studyRecord);
    verifyEqual(testCase,sha256(file),sha256(original.report.resultFile));
    % Each altered copy differs from the reusable MAT in one thing.
    payload=load(file);
    source=endsWith(payload.studyRecord.inputFiles.path,"/r1/PhaseSpeed.mat");
    verifyEqual(testCase,nnz(source),1);
    altered=repmat({payload},7,1);
    altered{1}.studyRecord.inputFiles.sha256(source)="different";
    altered{2}.studyRecord.selection.experimentId="another";
    altered{3}.studyRecord.inputFiles(source,:)=[];
    altered{4}.studyRecord.inputFiles=payload.studyRecord.inputFiles([1:end,find(source)],:);
    altered{5}=rmfield(payload,'studyRecord');
    if family=="RayleighLamb"
        altered{6}.nativeResult.problem.x0=2*payload.nativeResult.problem.x0;
    else
        altered{6}.nativeResult.physical.density_kgpm3=1051;
    end
    summary=endsWith(payload.studyRecord.inputFiles.path,"/summary.mat");
    verifyEqual(testCase,nnz(summary),1);
    altered{7}.studyRecord.inputFiles=payload.studyRecord.inputFiles([1:end,find(summary)],:);
    plan.saveResult=false; % No failure record, so the same case can run again.
    for k=1:numel(altered)
        variables=altered{k};save(file,'-struct','variables');
        lastwarn('');
        verifyError(testCase,@()runOceInversionBatch(plan,family),'lamb:study:RequestMismatch');
        verifyFalse(testCase,contains(string(lastwarn),"studyRecord"));
    end
end
end

function toggleLastByte(file)
fid=fopen(file,'r+');cleanup=onCleanup(@()fclose(fid)); %#ok<NASGU>
fseek(fid,-1,'eof');value=fread(fid,1,'*uint8');
fseek(fid,-1,'eof');fwrite(fid,bitxor(value,uint8(1)),'uint8');
end

function testSharedRecoveryFixtureRestoresCallerPath(testCase)
root=tempname;mkdir(root);oldPath=path;
cleanup=onCleanup(@()cleanupPresentationFixture(oldPath,root)); %#ok<NASGU>
folder=fullfile(root,'+oce','+io');mkdir(folder);
writeFixtureFunction(fullfile(folder,'loadAcquisitionTable.m'), ...
    ["function value=loadAcquisitionTable(varargin)","value=[];","end"]);
addpath(root,'-begin');
expectedPath=path;expectedFolder=pwd;
expectedLoader=which('oce.io.loadAcquisitionTable');
expectedRecovery=which('oce.results.recoverSummaryObservations');
verifyEqual(testCase,expectedLoader,fullfile(folder,'loadAcquisitionTable.m'));
checkSharedRecoveryFixturePath(testCase,false);
verifyEqual(testCase,path,expectedPath);
verifyEqual(testCase,pwd,expectedFolder);
verifyEqual(testCase,which('oce.io.loadAcquisitionTable'),expectedLoader);
verifyEqual(testCase,which('oce.results.recoverSummaryObservations'),expectedRecovery);
verifyError(testCase,@()checkSharedRecoveryFixturePath(testCase,true), ...
    'lamb:test:FixturePathFailure');
verifyEqual(testCase,path,expectedPath);
verifyEqual(testCase,pwd,expectedFolder);
verifyEqual(testCase,which('oce.io.loadAcquisitionTable'),expectedLoader);
verifyEqual(testCase,which('oce.results.recoverSummaryObservations'),expectedRecovery);
end

function checkSharedRecoveryFixturePath(testCase,fail)
[root,oceRoot,cases,cleanup]=sharedRecoveryFixture("Pulse"); %#ok<ASGLU>
% Execution re-adds this root at the end; competing producers must be absent.
addpath(fullfile(oceRoot,'src'),'-end');
verifyEqual(testCase,which('oce.io.loadAcquisitionTable'), ...
    fullfile(oceRoot,'src','+oce','+io','loadAcquisitionTable.m'));
verifyEqual(testCase,which('oce.results.recoverSummaryObservations'), ...
    fullfile(oceRoot,'src','+oce','+results','recoverSummaryObservations.m'));
if fail,error('lamb:test:FixturePathFailure','Injected fixture scope failure.');end
end

function testAlphaGammaPolicyPlanDoesNotNeedBandApproval(testCase)
[config,cleanup]=planningFixture("QH"); %#ok<ASGLU>
config.fit_frequency_selection="resolution_policy";
config.reduction="group_mean";
config=rmfield(config,{'full_band_reviewed','fit_frequency_hz'});
config.families=["RayleighLamb","mRLFE"];
verifyError(testCase,@()buildOceInversionPlans(config),'lamb:study:AlphaGammaPolicy');
config.families=["AEAlphaGamma","RayleighLamb"];
verifyError(testCase,@()buildOceInversionPlans(config),'lamb:study:AlphaGammaPolicyCurve');
verifyError(testCase,@()buildOceInversionPlans(rmfield(config,'curve')),'lamb:study:AlphaGammaPolicyCurve');
config.curve="raw";
plans=buildOceInversionPlans(config);
preview=runOceInversionBatch(plans{1},"AEAlphaGamma");
verifyFalse(testCase,preview.executed);
verifyTrue(testCase,all(preview.directionSummary.status=="planned"));
verifyTrue(testCase,all([plans{1}.cases.reduction]=="group_mean"));
verifyTrue(testCase,all([plans{2}.cases.reduction]=="group_mean"));
verifyFalse(testCase,isfield(runOceInversionBatch(plans{2},"RayleighLamb"),'directionSummary'));
verifyTrue(testCase,all(isnan(preview.directionSummary.pooledAccepted)));
plan=plans{1};plan.cases(1).curve="smoothed";
verifyError(testCase,@()runOceInversionBatch(plan,"AEAlphaGamma"),'lamb:study:AlphaGammaPolicyCurve');
verifyError(testCase,@()prepareOceInversionObservations(plan.cases(1)),'lamb:study:AlphaGammaPolicyCurve');
end

function testAlphaGammaPolicyPersistenceReuseAndDirections(testCase)
[root,oceRoot,cases,cleanup]=sharedRecoveryFixture("Pulse"); %#ok<ASGLU>
c=cases(1);
c.repetitions=["1","2"];c.fitFrequencySelection="resolution_policy";
c.reduction="group_mean";
c=rmfield(c,intersect(fieldnames(c),{'fullBandReviewed','fitFrequency_Hz'}));
plan=struct('experimentRoot',root,'oceRepositoryRoot',oceRoot, ...
    'inversionsRoot',fullfile(root,'output'),'cases',c,'execute',true, ...
    'saveResult',true,'exportFigure',false);
file=fullfile(root,'fixture-observations.mat');
saved=load(file);observations=saved.observations;
for j=1:2
    observations(j).acquisition_metadata.strain_percent=0;
    observations(j).acquisition_metadata.rep_id=string(j);
    observations(j).acquisition_metadata.material="fixture";
end
save(file,'observations');
verifyError(testCase,@()runOceInversionBatch(plan,"AEAlphaGamma"),'lamb:study:MissingOceQuality');
historical=observations(2).scientific_result;
observations(2).scientific_result.acquisition.angular_mapping=struct( ...
    'pattern',"alternating",'axis_angles_deg',0,'canonical_to_stored_bmode',1,'reverse_lateral',true);
observations(2).scientific_result.angular.source_direction_indices=[2 1];
save(file,'observations');
study=resolveOceInversionPaths(c,"AEAlphaGamma");
verifyError(testCase,@()prepareOceInversionObservations(study), ...
    'lamb:oceIntegration:IncompatibleAngularDirection');
observations(2).scientific_result=historical;
% A distinct destination retains the earlier failure record.
plan.inversionsRoot=fullfile(root,'with_quality');
for j=1:2
    for d=1:2
        q=struct('guard_cycles_per_m',[20 40], ...
            'availability',categorical(repmat("measured",4,2)), ...
            'crop_limited',false(4,2));
        q.availability(2,1)="unavailable_no_alternative";
        if j==1
            q.crop_limited(4,1)=true;
        else
            q.availability(4,1)="not_evaluated";
        end
        observations(j).scientific_result.dispersion.estimators.kf_ridge.directions(d).ridge.quality=q;
    end
end
save(file,'observations');
plan.cases(2)=c;plan.cases(2).direction="right";
result=runOceInversionBatch(plan,"AEAlphaGamma");
verifyEqual(testCase,result.report.status,["completed";"completed"]);
for j=1:2
    saved=load(result.report.resultFile(j));
    r=result.results{j};
    verifyEqual(testCase,saved.statisticalReport,r.statisticalReport);
    verifyEqual(testCase,saved.studyRecord.selectionPolicy,"plate_v4");
    verifyEqual(testCase,saved.studyRecord.guardBySource.guard_cycles_per_m,[20;20]);
    verifyEqual(testCase,saved.observationReview.alertDiagnosticNotEvaluable, ...
        repmat([false;false;false;true],2,1));
    verifyEqual(testCase,saved.assembly.groupMap.sourceRows,{[1;5];[2;6];[4;8]});
    verifyEqual(testCase,saved.nativeResult,r.nativeResult);
    verifyEqual(testCase,result.directionSummary.aeAlphaGammaNumericalAccepted(j),double(r.nativeResult.accepted));
    verifyEqual(testCase,result.directionSummary.pooledTheta_Pa(j),r.statisticalReport.theta_Pa);
    routes=r.statisticalReport.routes;
    verifyEqual(testCase,result.directionSummary.pooledAccepted(j),double(routes.accepted(routes.route=="group_mean")));
    verifyEqual(testCase,result.directionSummary.pooledInterval95_Pa(j,:),r.statisticalReport.interval95_Pa);
end
pairs=result.directionComparison;
verifyEqual(testCase,pairs.rightMinusLeft_Pa,diff(result.directionSummary.pooledTheta_Pa));
verifyEqual(testCase,pairs.leftInterval95_Pa,result.directionSummary.pooledInterval95_Pa(1,:));
verifyEqual(testCase,pairs.rightInterval95_Pa,result.directionSummary.pooledInterval95_Pa(2,:));
plan.reuseOnly=true;
again=runOceInversionBatch(plan,"AEAlphaGamma");
verifyTrue(testCase,again.results{1}.reusedResult);
verifyEqual(testCase,again.results{1}.statisticalReport,result.results{1}.statisticalReport);
study=again.cases{1};
study.saveResult=false;study.showFigure=true;study.plotTargetFrequency_Hz=1000;
displayed=executeOceInversionStudy(study,"AEAlphaGamma",oceRoot);
verifyEqual(testCase,displayed.figureEvidence.displayedObservationMask,[false;true;false]);
verifyEqual(testCase,displayed.figureEvidence.observations.Cp_mps,displayed.nativeResult.experimental.Cp_mps);

% Large between-acquisition scatter separates joint and pooled acceptance.
for j=1:2
    observations(j).scientific_result.dispersion.estimators.kf_ridge.directions(1) ...
        .phase_speed_curve.raw_phase_speed_m_per_s=(j-0.5)*[4 4.15 4.25 4.4];
end
save(file,'observations');
c.reduction="native_rows";c.outputTag="joint_scatter";
plan.cases=c;plan.saveResult=false;plan.reuseOnly=false;
joint=runOceInversionBatch(plan,"AEAlphaGamma");
verifyEqual(testCase,joint.directionSummary.aeAlphaGammaNumericalAccepted,0);
verifyEqual(testCase,joint.directionSummary.pooledAccepted,1);
verifyEqual(testCase,joint.directionSummary.pooledTheta_Pa,joint.results{1}.statisticalReport.theta_Pa);
native=joint.results{1}.nativeResult;
verifyEqual(testCase,joint.directionSummary.nativeTheta_Pa,native.alpha_Pa-native.gamma_Pa);
end

function testRlPolicyAndGroupMeanShareAlphaGammaSelectionAndReuse(testCase)
for mode=["Pulse","QH"]
    checkRlPolicyAndGroupMean(testCase,mode);
end
end

function checkRlPolicyAndGroupMean(testCase,mode)
[root,oceRoot,cases,cleanup]=sharedRecoveryFixture(mode); %#ok<ASGLU>
file=fullfile(root,'fixture-observations.mat');
saved=load(file);observations=saved.observations;
for j=1:2
    observations(j).acquisition_metadata.strain_percent=0;
    observations(j).acquisition_metadata.rep_id=string(j);
    observations(j).acquisition_metadata.material="fixture";
    observations(j).scientific_result.dispersion.estimators.kf_ridge.directions(1).ridge.quality= ...
        struct('guard_cycles_per_m',[160 320],'crop_limited',false(4,2), ...
        'availability',categorical(repmat("measured",4,2)));
end
save(file,'observations');
c=cases(1);c.repetitions=["1","2"];c.outputTag="grouped";c.plotTargetFrequency_Hz=1000;
% The fixture bounds exclude the optimum of these speeds.
c.fitConfig.bounds.mu_Pa=[1000 1e6];
c.fitFrequencySelection="resolution_policy";c.reduction="group_mean";
plan=struct('experimentRoot',root,'oceRepositoryRoot',oceRoot, ...
    'inversionsRoot',fullfile(root,'output'),'cases',c,'execute',true, ...
    'saveResult',true,'exportFigure',true);
rl=runOceInversionBatch(plan,"RayleighLamb");
plan.exportFigure=false;
ae=runOceInversionBatch(plan,"AEAlphaGamma");
r=rl.results{1};
verifyEqual(testCase,rl.report.status,"completed");
verifyEqual(testCase,r.assembly,ae.results{1}.assembly);
verifyEqual(testCase,r.observationReview,ae.results{1}.observationReview);
verifyEqual(testCase,r.nativeResult.Cp_exp_mps,ae.results{1}.nativeResult.experimental.Cp_mps);
verifyEqual(testCase,r.figureEvidence.observations.observedCp_mps,r.nativeResult.Cp_exp_mps);
if mode=="Pulse"
    verifyTrue(testCase,any(r.observationReview.policyExclusionReason=="below_guard"));
    verifyEqual(testCase,r.statisticalReport.precision.df,1);
end
comparison=compareOceGroupMeanFits(r,ae.results{1});
verifyEqual(testCase,comparison.groups.meanCp_mps,r.nativeResult.Cp_exp_mps);
% The comparison draws the means of the single-case figure, which samples only Pulse.
% The AE alpha-gamma batch exported no figure and still recorded the same mapping.
verifyEqual(testCase,comparison.groups.sampledForDisplay,r.figureEvidence.displayObservationMask);
verifyEqual(testCase,all(comparison.groups.sampledForDisplay),mode=="QH");
verifyEqual(testCase,ae.results{1}.graphicSamplingMapping,r.graphicSamplingMapping);

archive=load(rl.report.resultFile);
verifyEqual(testCase,archive.statisticalReport,r.statisticalReport);
verifyEqual(testCase,archive.studyRecord.selectionPolicy,"plate_v4");
verifyEqual(testCase,archive.studyRecord.selection.reduction,"group_mean");
sha256=@()oceInversionProvenance(rl.report.resultFile,"",false).inputFiles.sha256;
bytes=sha256();
plan.reuseOnly=true;
again=runOceInversionBatch(plan,"RayleighLamb");
verifyTrue(testCase,again.results{1}.reusedResult);
verifyEqual(testCase,again.results{1}.statisticalReport,r.statisticalReport);
verifyEqual(testCase,sha256(),bytes);

% A different reduction, selection or original row is another request.
plan.saveResult=false;
other=plan;other.cases.reduction="native_rows";
verifyError(testCase,@()runOceInversionBatch(other,"RayleighLamb"),'lamb:study:RequestMismatch');
other=plan;other.cases.fitFrequencySelection="interval";other.cases.fitFrequency_Hz=[500 2500];
verifyError(testCase,@()runOceInversionBatch(other,"RayleighLamb"),'lamb:study:RequestMismatch');
altered=archive;altered.assembly.experimental.Cp_mps(end)=altered.assembly.experimental.Cp_mps(end)+1;
save(rl.report.resultFile,'-struct','altered');
verifyError(testCase,@()runOceInversionBatch(plan,"RayleighLamb"),'lamb:study:RequestMismatch');
altered=archive;altered.studyRecord.guardBySource.guard_cycles_per_m(1)=1;
save(rl.report.resultFile,'-struct','altered');
verifyError(testCase,@()runOceInversionBatch(plan,"RayleighLamb"),'lamb:study:RequestMismatch');

% Each option works alone. Policy rows keep the original observations.
plan.reuseOnly=false;plan.saveResult=true;
plan.cases.outputTag="policy_only";plan.cases.reduction="native_rows";
policyOnly=runOceInversionBatch(plan,"RayleighLamb");
verifyEqual(testCase,policyOnly.results{1}.nativeResult.Cp_exp_mps,r.assembly.experimental.Cp_mps);
verifyFalse(testCase,isfield(policyOnly.results{1},'statisticalReport'));
verifyFalse(testCase,isfield(load(policyOnly.report.resultFile),'statisticalReport'));
plan.reuseOnly=true;
verifyTrue(testCase,runOceInversionBatch(plan,"RayleighLamb").results{1}.reusedResult);
% An equal mask does not make a policy result a manual one, with or without saving.
other=plan;other.cases.fitFrequencySelection="all";other.cases.fullBandReviewed=true;
other.cases.observationMask=r.observationReview.validMask;
for saving=[true,false]
    other.saveResult=saving;
    verifyError(testCase,@()runOceInversionBatch(other,"RayleighLamb"),'lamb:study:RequestMismatch');
end
plan.reuseOnly=false;
plan.cases.outputTag="mean_only";plan.cases.reduction="group_mean";
plan.cases.fitFrequencySelection="interval";plan.cases.fitFrequency_Hz=[500 2500];
meanOnly=runOceInversionBatch(plan,"RayleighLamb");
verifyFalse(testCase,isfield(meanOnly.results{1}.studyRecord,'selectionPolicy'));
verifyEqual(testCase,meanOnly.results{1}.statisticalReport.estimator,"group_mean");
plan.reuseOnly=true;
verifyTrue(testCase,runOceInversionBatch(plan,"RayleighLamb").results{1}.reusedResult);
end

function testQhPolicyUsesRegisteredGroupsAndOriginalTargetBins(testCase)
[root,oceRoot,cases,cleanup]=sharedRecoveryFixture("QH"); %#ok<ASGLU>
file=fullfile(root,'fixture-observations.mat');
saved=load(file);observations=saved.observations;
for j=1:2
    observations(j).acquisition_metadata.strain_percent=0;
    observations(j).acquisition_metadata.frequency_Hz=1000*j;
    q=struct('guard_cycles_per_m',[20 40],'crop_limited',false(4,2), ...
        'availability',categorical(repmat("measured",4,2)));
    observations(j).scientific_result.dispersion.estimators.kf_ridge.directions(1).ridge.quality=q;
end
save(file,'observations');
c=cases(1);c.fitFrequencySelection="resolution_policy";
plan=struct('experimentRoot',root,'oceRepositoryRoot',oceRoot,'inversionsRoot',fullfile(root,'out'), ...
    'cases',c,'execute',true,'saveResult',false,'exportFigure',false);
joint=runOceInversionBatch(plan,"AEAlphaGamma");
plan.cases.reduction="group_mean";
grouped=runOceInversionBatch(plan,"AEAlphaGamma");
r=grouped.results{1};
verifyEqual(testCase,r.assembly.groupMap.physicalFrequency_Hz,[1000;2000]);
verifyEqual(testCase,r.assembly.groupMap.observedFrequency_Hz,[1000;1000]);
verifyEqual(testCase,r.nativeResult,joint.results{1}.nativeResult);
verifyEqual(testCase,r.assembly.lineage(1).prepared.experimental.source.estimatorEvidence.ridgeQuality,q);
verifyEqual(testCase,r.statisticalReport.precision.reason,"insufficient_groups_for_precision");
end

function [root,oceRoot,cases,cleanup]=sharedRecoveryFixture(mode)
% Narrow producer double for recovery counts/races; live OCE compatibility
% is verified separately by verifyOceCrossRepositoryContract.
root=tempname;mkdir(root);oldPath=path;
cleanup=onCleanup(@()cleanupPresentationFixture(oldPath,root));
% Keep the producer double isolated even when execution moves its src to -end.
% The existing cleanup restores every original entry and its ordering.
for entry=string(strsplit(oldPath,pathsep))
    if entry~="" && isfolder(fullfile(entry,'+oce'))
        rmpath(char(entry));
    end
end
oceRoot=fullfile(root,'oce');
folder=fullfile(oceRoot,'src','+oce','+results');mkdir(folder);
writeFixtureFunction(fullfile(folder,'recoverSummaryObservations.m'),[ ...
    "function observations=recoverSummaryObservations(root,summary)", ...
    "fid=fopen(fullfile(root,'recovery-calls.txt'),'a');fprintf(fid,'recover\n');fclose(fid);", ...
    "saved=load(fullfile(root,'fixture-observations.mat'));observations=saved.observations;", ...
    "if isfile(fullfile(root,'change-during-recovery.flag'))", ...
    "fid=fopen(observations(2).result_file,'a');fprintf(fid,'changed');fclose(fid);", ...
    "end","end"]);
writeFixtureFunction(fullfile(folder,'resolveSummarySourceReferences.m'),[ ...
    "function [files,metadata]=resolveSummarySourceReferences(root,summary)", ...
    "refs=replace(string(summary.source.index.result_file),char(92),'/');", ...
    "if any(~startsWith(refs,'Results/'))", ...
    "error('OCE:Results:InvalidSummarySource','Rejected by owner fixture.');", ...
    "end", ...
    "files=fullfile(root,refs);", ...
    "metadata=string(fullfile(root,'Params','Stretch_1p00000','AcquisitionParams_Stretch_1p00000.mat'));", ...
    "end"]);
folder=fullfile(oceRoot,'src','+oce','+io');mkdir(folder);
writeFixtureFunction(fullfile(folder,'loadAcquisitionTable.m'),[ ...
    "function [T,file]=loadAcquisitionTable(root,sub)", ...
    "file=fullfile(root,'Params',sub,'AcquisitionParams_'+sub+'.mat');", ...
    "saved=load(file,'acquisition_table');T=saved.acquisition_table;","end"]);
sub="Stretch_1p00000";
params=fullfile(root,'Params',sub);mkdir(params);
modeText="pulse";if mode=="QH",modeText="quasi_harmonic";end
acquisition_table=table(repmat("synthetic",2,1),repmat(sub,2,1),["r1";"r2"], ...
    repmat("001",2,1),repmat("1",2,1),repmat(modeText,2,1), ...
    repmat("320.01",2,1),[1000;1000],[0;10], ...
    'VariableNames',{'experiment_id','sub_experiment','run_id','sample_id', ...
    'rep_id','excitation_type','period_us','frequency_Hz','strain_percent'});
save(fullfile(params,'AcquisitionParams_'+sub+'.mat'),'acquisition_table');
observations=repmat(struct('summary_source_row',[],'result_file',"", ...
    'acquisition_metadata',table(),'scientific_result',struct(),'provenance',""),2,1);
for k=1:2
    relative=fullfile("Results",sub,"r"+k,"PhaseSpeed.mat");
    file=fullfile(root,relative);mkdir(fileparts(file));writeFixtureFunction(file,"abc");
    direction=struct('ridge',struct('valid_mask',[true true false true], ...
        'interpolated_mask',[false false true false], ...
        'extrapolated_mask',false(1,4)), ...
        'phase_speed_curve',struct('raw_phase_speed_m_per_s',[3 4 5 6]+k, ...
        'smoothed_phase_speed_m_per_s',[3 4 5 6]+k), ...
        'target_selection',struct('selected_bin_index',2));
    result=struct('schema',struct('name',"oce_phase_speed_result",'version',4), ...
        'processing_run_id',"synthetic_run", ...
        'acquisition',struct('experiment_id',"synthetic",'subexperiment_id',sub,'run_id',"r"+k), ...
        'dispersion',struct('directions',struct('scan_axis_index',{1,1}, ...
        'direction',{"left","right"}),'scan_axis_angles_deg',0, ...
        'estimators',struct('kf_ridge',struct('frequency_axis_hz',[600 1000 1500 2000], ...
        'directions',repmat(direction,1,2))), ...
        'target_frequency',struct('source',"resolved_filter_center",'requested_hz',1000), ...
        'filter_effective_passband_hz',[500 2500]), ...
        'borders',struct('directional_mean_thickness_mm',[.4 .6]+k*.1), ...
        'angular',struct('source_direction_indices',[1 2],'full_circle_angles_deg',[0 180]));
    observations(k)=struct('summary_source_row',k,'result_file',string(file), ...
        'acquisition_metadata',acquisition_table(k,:),'scientific_result',result, ...
        'provenance',"matching_processing_run_id_only"); %#ok<AGROW>
    references(k,1)=relative; %#ok<AGROW>
end
save(fullfile(root,'fixture-observations.mat'),'observations');
experiment=struct('source',struct('index',table(references,'VariableNames',{'result_file'})));
summary=fullfile(root,'Results',sub,'summary.mat');save(summary,'experiment');
for k=1:2
    c=baseCase(root,sub);c.experimentId="synthetic";c.sampleId="001";
    c.excitationMode=mode;c.repetitions="1";c.condition=struct('strain_percent',(k-1)*10);
    c.conditionId="state"+k;c.direction="left";if k==2,c.direction="right";end
    c.estimator="kf_ridge";c.curve="raw";c.saveResult=false;c.showFigure=false;
    c.exportFigure=false;c.reuseOnly=false;c.observationMask=[];
    c.thicknessPolicy="oce_median_per_case";
    c.physical=struct('density_kgpm3',1050,'thickness_m',NaN);c.fitOptions=struct();
    c.fitConfig=struct('branchName',"A0",'freeParams',"mu_Pa", ...
        'fixedParams',struct('density_kgpm3',1050,'thickness_m',.0005,'poisson_ratio',.4999), ...
        'initialGuess',struct('mu_Pa',10000),'bounds',struct('mu_Pa',[1000 100000]));
    c.review=struct('thicknessSource',"",'thicknessJustification',"", ...
        'densitySource',"Synthetic density",'fitParameterJustification',"Synthetic probe", ...
        'modelAssumptionsJustification',"Synthetic A0 probe");
    cases(k)=c; %#ok<AGROW>
end
addpath(fullfile(oceRoot,'src'),'-begin');
end

function [root,oceRoot,cleanup]=presentationFailureFixture()
% Replace external/scientific collaborators only; exercise actual workflow
% execution, provenance persistence, error reporting and continuation.
root=tempname;mkdir(root);mock=fullfile(root,'mocks');mkdir(mock);
oceRoot=fullfile(root,'oce');
oceFolder=fullfile(oceRoot,'src','+oce','+results');mkdir(oceFolder);
writeFixtureFunction(fullfile(oceFolder,'recoverSummaryObservations.m'), ...
    ["function value=recoverSummaryObservations(varargin)","value=[];","end"]);
writeFixtureFunction(fullfile(oceFolder,'resolveSummarySourceReferences.m'), ...
    ["function value=resolveSummarySourceReferences(varargin)","value=[];","end"]);
ioFolder=fullfile(oceRoot,'src','+oce','+io');mkdir(ioFolder);
writeFixtureFunction(fullfile(ioFolder,'loadAcquisitionTable.m'), ...
    ["function value=loadAcquisitionTable(varargin)","value=[];","end"]);
writeFixtureFunction(fullfile(mock,'prepareOceInversionObservations.m'),[ ...
    "function [inputs,recovery]=prepareOceInversionObservations(study,recovery)", ...
    "if nargin<2,recovery=[];end", ...
    "hashes=oceInversionProvenance(study.summaryFile,fileparts(which('startup')));", ...
    "data=struct('frequency_Hz',[1000;2000],'Cp_mps',[3;4],'validMask',true(2,1));", ...
    "inputs=struct('inputHashes',hashes.inputFiles,'assembly',struct('experimental',data), ...", ...
    "'observationReview',table(),'frequencySelectionMapping',table(), ...", ...
    "'graphicSamplingMapping',table(),'sourceResultFiles',string(study.summaryFile),'sourceMetadata',struct());", ...
    "if study.conditionId==""persistence_failure"",inputs.inputHashes.sha256(:)=""changed"";end", ...
    "end"]);
writeFixtureFunction(fullfile(mock,'reviewOceInversionPhysics.m'),[ ...
    "function [data,physics,review]=reviewOceInversionPhysics(study,assembly,varargin)", ...
    "data=assembly.experimental;physics=study.physical;review=study.review;", "end"]);
writeFixtureFunction(fullfile(mock,'fitOceInversionNative.m'),[ ...
    "function [native,reused,physics]=fitOceInversionNative(study,assembly,data,physics,varargin)", ...
    "if isfield(study,'duringFit'),study.duringFit();end", ...
    "native=struct('validMask',data.validMask,'regressionRMSE_Pa',12,'accepted',false);", ...
    "reused=study.reuseOnly && isfile(study.resultFile);", "end"]);
writeFixtureFunction(fullfile(mock,'renderOceInversionStudy.m'),[ ...
    "function [fig,evidence,paths]=renderOceInversionStudy(study,varargin)", ...
    "if study.conditionId==""initial"",error('lamb:test:ExportFailure','Injected export failure');end", ...
    "if study.conditionId==""late"" && study.exportFigure,error('lamb:test:LateFailure','Injected late failure');end", ...
    "own=struct('late',[0 5],'next',[0 2],'third',[-3 1],'reuse_saved',[0 1]);", ...
    "used=struct('PhaseSpeedLimits',own.(study.conditionId));", ...
    "if isfield(study,'displayLimits'),used=study.displayLimits;end", ...
    "fig=[];evidence=struct('displayLimits',used,'exported',study.exportFigure);paths=struct();", "end"]);
folder=fullfile(root,'Results','Stretch_1p00000');mkdir(folder);
value=1;save(fullfile(folder,'summary.mat'),'value');
oldPath=path;addpath(mock,'-begin');
cleanup=onCleanup(@()cleanupPresentationFixture(oldPath,root));
end

function writeFixtureFunction(file,lines)
fid=fopen(file,'w');cleanup=onCleanup(@()fclose(fid));
fprintf(fid,'%s\n',lines);
end

function cleanupPresentationFixture(oldPath,root)
path(oldPath);
rmdir(root,'s');
end
