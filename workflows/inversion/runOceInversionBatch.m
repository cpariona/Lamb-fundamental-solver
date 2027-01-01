function [batchResult, recovery] = runOceInversionBatch(plan, family, recovery)
%RUNOCEINVERSIONBATCH Execute a list of independently reviewed OCE studies.
% PLAN.experimentRoot: machine-local experiment anchor.
% PLAN.oceRepositoryRoot: machine-local OCE code checkout.
% PLAN.inversionsRoot: optional absolute output root; defaults to OCE_Inversions
%   alongside OCE_Experiments when experimentRoot is OCE_Experiments/<experiment>.
% FAMILY: "RayleighLamb", "mRLFE", "AEAlphaGamma" or "AcoustoelasticIOPHGO".
% PLAN.cases: scalar struct or struct array, each with exact observation,
% model, frequency, physical-review and optional outputRelativeFolder choices.
% PLAN.execute: false (default) returns read-only output plan without fitting.
% PLAN.saveResult, PLAN.exportFigure: write flags, default true only on execute.
% Figures are drawn after all fits, with the same limits in every case.
% PLAN.continueOnError: false (default) stops rather than hiding failures.
% The same executeOceInversionStudy owner runs one case for human/batch callers.
% Optional recovery input/output shares one summary across batches/families.
% It contains original OCE products only and is never stored in batch results.
if nargin<3,recovery=[];end
assert(isstruct(plan)&&isscalar(plan)&&isfield(plan,'cases')&& ...
    isstruct(plan.cases)&&~isempty(plan.cases), ...
    'lamb:batch:InvalidPlan','A nonempty reviewed struct array is required.');
family=string(family);
assert(any(family==["RayleighLamb","mRLFE","AEAlphaGamma","AcoustoelasticIOPHGO"]), ...
    'lamb:batch:Model','Unknown model.');
execute=false;
if isfield(plan,'execute'),execute=plan.execute;end
validateattributes(execute,{'logical'},{'scalar'});
saveResult=true;exportFigure=true;continueOnError=false;
if isfield(plan,'saveResult'),saveResult=plan.saveResult;end
if isfield(plan,'exportFigure'),exportFigure=plan.exportFigure;end
if isfield(plan,'continueOnError'),continueOnError=plan.continueOnError;end
for flag={saveResult,exportFigure,continueOnError}
    validateattributes(flag{1},{'logical'},{'scalar'});
end
assert(isfield(plan,'experimentRoot')&&isfield(plan,'oceRepositoryRoot'), ...
    'lamb:batch:Roots','Supply experiment and OCE source repository roots.');
if isfield(plan,'inversionsRoot') && ~isempty(plan.inversionsRoot) && ...
        ~(isscalar(string(plan.inversionsRoot)) && ...
          strlength(strtrim(string(plan.inversionsRoot)))==0)
    inversionsRoot=string(plan.inversionsRoot);
else
    inversionsRoot=defaultOceInversionsRoot(plan.experimentRoot);
    assert(inversionsRoot~="",'lamb:batch:InversionsRoot', ...
        ['The default inversionsRoot requires experimentRoot under ' ...
         'OCE_Experiments/<experiment>. For another layout, supply an ' ...
         'absolute plan.inversionsRoot.']);
end
n=numel(plan.cases);
cases=cell(n,1);outputs=strings(n,1);figureFolders=outputs;subexperiments=outputs;
for j=1:n
    caseStudy=plan.cases(j);
    caseStudy.experimentRoot=string(plan.experimentRoot);
    caseStudy.inversionsRoot=inversionsRoot;
    caseStudy.saveResult=saveResult;
    caseStudy.exportFigure=exportFigure;
    caseStudy.showFigure=exportFigure;
    caseStudy.figureVisible=false;
    caseStudy.existingNativeResult=[];
    caseStudy.existingAssembly=[];
    % plan.execute=true is explicit authorization for a new fit unless the
    % batch itself explicitly requests reuse-only for every case.
    caseStudy.reuseOnly=~execute;
    if isfield(plan,'reuseOnly')
        validateattributes(plan.reuseOnly,{'logical'},{'scalar'});
        caseStudy.reuseOnly=plan.reuseOnly;
    end
    assert(isfield(caseStudy,'fitFrequencySelection') && ...
        any(string(caseStudy.fitFrequencySelection)==["interval","explicit","all","resolution_policy"]), ...
        'lamb:batch:BandReview','Each case requires an explicit frequency selection.');
    if string(caseStudy.fitFrequencySelection)=="all"
        assert(isfield(caseStudy,'fullBandReviewed') && ...
            isequal(caseStudy.fullBandReviewed,true), ...
            'lamb:batch:BandReview', ...
            'Using all frequencies requires an explicit reviewed approval per case.');
    elseif string(caseStudy.fitFrequencySelection)~="resolution_policy"
        assert(isfield(caseStudy,'fitFrequency_Hz')&&~isempty(caseStudy.fitFrequency_Hz), ...
            'lamb:batch:BandReview','Provide a reviewed frequency interval or explicit bins.');
    end
    if ~isfield(caseStudy,'plotTargetFrequency_Hz')
        caseStudy.plotTargetFrequency_Hz=[];
    end
    if ~isfield(caseStudy,'displayLabel'),caseStudy.displayLabel="";end
    if ~isfield(caseStudy,'displaySubtitle'),caseStudy.displaySubtitle="";end
    if ~isfield(caseStudy,'summaryFile'),caseStudy.summaryFile="";end
    if family=="AcoustoelasticIOPHGO"
        % Structural SI/native translation only; no OCE read and no forward solve.
        buildOceAeIopHgoFitConfig(caseStudy.ae);
    end
    caseStudy=resolveOceInversionPaths(caseStudy,family);
    outputs(j)=string(caseStudy.resultFile);
    figureFolders(j)=string(caseStudy.figureFolder);
    subexperiments(j)=string(caseStudy.subexperimentId);
    cases{j}=caseStudy;
end
% An archived MAT can lie outside the folder that receives its new figures.
samePath=@(paths) numel(unique(lower(replace(paths,char(92),"/"))))<n;
assert(~samePath(outputs) && ~samePath(figureFolders), ...
    'lamb:batch:DuplicateOutput', ...
    'Cases must use distinct output tags or relative folders.');
if execute
    for j=1:n
        if saveResult
            if cases{j}.reuseOnly
                assert(isfile(cases{j}.resultFile),'lamb:study:MissingReuseResult', ...
                    'Reuse-only batch requires an existing inversion MAT.');
            else
                assert(~isfile(cases{j}.resultFile),'lamb:study:OutputExists', ...
                    'Refusing batch overwrite: %s',cases{j}.resultFile);
            end
            assert(~isfile(fullfile(cases{j}.figureFolder,"inversion_failure.mat")), ...
                'lamb:study:OutputExists','A failure record already exists for this case.');
        end
        if exportFigure
            assert(~isfile(fullfile(cases{j}.figureFolder,"inversion.fig"))&& ...
                ~isfile(fullfile(cases{j}.figureFolder,"inversion.tif")), ...
                'lamb:study:OutputExists','Refusing batch overwrite of figures.');
        end
    end
end
status=repmat("planned",n,1);
messages=strings(n,1);
selectedRows=nan(n,1);
metricValue=nan(n,1);
metricUnit=strings(n,1);
nativeAccepted=nan(n,1); % AE alpha-gamma native acceptance only; NaN for RL, mRLFE and AE.
results=cell(n,1);
failureFiles=strings(n,1);
if execute
    for j=1:n
        try
            fitOnly=cases{j};fitOnly.deferFigure=true;
            [results{j},executionError,recovery]=executeOceInversionStudy( ...
                fitOnly,family,plan.oceRepositoryRoot,recovery);
            native=results{j}.nativeResult;
            selectedRows(j)=nnz(native.validMask);
            if family=="AEAlphaGamma"
                metricValue(j)=native.regressionRMSE_Pa;
                metricUnit(j)="Pa";
                nativeAccepted(j)=double(native.accepted);
            else
                % RL, mRLFE and AE report their native phase-speed RMSE over the
                % fixed mask. None is a physical acceptance criterion.
                metricValue(j)=native.metrics.RMSE;
                metricUnit(j)="m/s";
            end
            if ~isempty(executionError),rethrow(executionError);end
            status(j)="completed";
        catch exception
            [status(j),messages(j),failureFiles(j)]=reportFailure( ...
                j,cases{j},family,exception,results{j},saveResult);
            if ~continueOnError,rethrow(exception);end
        end
    end
    fitted=find(status=="completed")';
    if exportFigure && ~isempty(fitted)
        displayLimits=comparableLimits(results(fitted),family);
        for j=fitted
            cases{j}.displayLimits=displayLimits;
            results{j}.completedThrough="persistence";
            try
                [results{j}.figure,results{j}.figureEvidence,results{j}.figurePaths]= ...
                    renderOceInversionStudy(cases{j},results{j},results{j}.nativeResult, ...
                    results{j}.review,family);
                results{j}.completedThrough="presentation";
            catch exception
                [status(j),messages(j),failureFiles(j)]=reportFailure( ...
                    j,cases{j},family,exception,results{j},saveResult);
                if ~continueOnError,rethrow(exception);end
            end
        end
    end
end
report=table((1:n)',subexperiments,outputs,status,selectedRows, ...
    metricValue,metricUnit,nativeAccepted,messages,failureFiles, ...
    'VariableNames',{'caseIndex','subexperimentId','resultFile','status', ...
    'selectedObservations','nativeRMSE','nativeRMSEUnit','aeAlphaGammaNumericalAccepted', ...
    'message','failureRecordFile'});
batchResult=struct('family',family,'executed',execute,'report',report, ...
    'cases',{cases},'results',{results});
policy=find(cellfun(@(c) c.fitFrequencySelection=="resolution_policy",cases));
if ~isempty(policy)
    [batchResult.directionSummary,batchResult.directionComparison]= ...
        alphaGammaDirections(cases,results,report,policy);
end
end

function limits=comparableLimits(results,family)
% Envelope of the limits that each case would get alone, so none is clipped more.
native=cellfun(@(r) r.nativeResult,results,'UniformOutput',false);
pick=@(read) cellfun(read,native,'UniformOutput',false);
if family=="AEAlphaGamma"
    speed=pick(@(r) r.experimental.Cp_mps(r.validMask));
    limits=struct( ...
        'PhaseSpeedLimits',resolveInversePhaseSpeedLimits(speed,'Mode',"robust"), ...
        'RegressionLimits',resolveInversePhaseSpeedLimits( ...
            pick(@(r) r.physical.density_kgpm3*r.experimental.Cp_mps(r.validMask).^2), ...
            'Mode',"robust",'Quantity',"regression"), ...
        'ResidualLimits',resolveInversePhaseSpeedLimits( ...
            pick(@(r) r.regressionResidual_Pa(r.validMask)),'Mode',"robust",'Quantity',"residual"));
else
    limits=struct( ...
        'PhaseSpeedLimits',resolveInversePhaseSpeedLimits(pick(@shownSpeeds)), ...
        'ResidualLimits',resolveInversePhaseSpeedLimits( ...
            pick(@(r) r.residualInfo.rawResiduals_mps),'Quantity',"speed_residual"));
end
end

function values=shownSpeeds(r)
rows=isfinite(r.frequency_Hz(:)) & r.frequency_Hz(:)>0;
values=[r.Cp_exp_mps(rows);r.Cp_fit_mps(rows)];
end

function [status,message,file]=reportFailure(index,study,family,exception,result,saveResult)
status="failed";file="";
if ~isempty(result),status="partial";end
message=string(exception.identifier)+" | "+string(exception.message);
if ~saveResult,return;end
try
    file=persistFailedCase(study,family,exception,result);
catch archiveError
    warning('lamb:batch:FailurePersistence', ...
        'Could not persist failed case %d: %s',index,archiveError.message);
end
end

function [directions,pairs]=alphaGammaDirections(cases,results,report,indices)
directions=report(indices,{'caseIndex','subexperimentId','status','aeAlphaGammaNumericalAccepted'});
count=height(directions);
directions.sampleId=strings(count,1);
directions.conditionId=strings(count,1);
directions.excitationMode=strings(count,1);
directions.period_us=strings(count,1);
directions.scanAxisIndex=nan(count,1);
directions.direction=strings(count,1);
directions.reduction=repmat("native_rows",count,1);
directions.nativeTheta_Pa=nan(count,1);
directions.pooledTheta_Pa=nan(count,1);
directions.pooledInterval95_Pa=nan(count,2);
directions.pooledAccepted=nan(count,1);
directions.evaluationSummary=strings(count,1);
for j=1:count
    c=cases{indices(j)};
    for field=["sampleId","conditionId","excitationMode","scanAxisIndex","direction"]
        directions.(field)(j)=c.(field);
    end
    if isfield(c,'period_us'),directions.period_us(j)=c.period_us;end
    if isfield(c,'reduction'),directions.reduction(j)=c.reduction;end
    if isfield(results{indices(j)},'nativeResult')
        native=results{indices(j)}.nativeResult;
        directions.nativeTheta_Pa(j)=native.alpha_Pa-native.gamma_Pa;
    end
    if isfield(results{indices(j)},'statisticalReport')
        stats=results{indices(j)}.statisticalReport;
        directions.pooledTheta_Pa(j)=stats.theta_Pa;
        directions.pooledInterval95_Pa(j,:)=stats.interval95_Pa;
        directions.pooledAccepted(j)=stats.routes.accepted(stats.routes.route=="group_mean");
        directions.evaluationSummary(j)=stats.evaluationSummary;
    end
end
left=zeros(0,1);right=zeros(0,1);
for j=find(directions.direction=="left")'
    a=cases{indices(j)};
    candidates=find(directions.direction=="right" & directions.subexperimentId==a.subexperimentId & ...
        directions.sampleId==a.sampleId & directions.conditionId==a.conditionId & ...
        directions.excitationMode==a.excitationMode & directions.period_us==directions.period_us(j) & ...
        directions.scanAxisIndex==a.scanAxisIndex & directions.reduction==directions.reduction(j));
    for k=candidates'
        b=cases{indices(k)};
        if a.experimentId==b.experimentId && isequaln(a.condition,b.condition) && ...
                isequal(sort(string(a.repetitions(:))),sort(string(b.repetitions(:)))) && ...
                a.curve==b.curve && isequaln(a.fitOptions,b.fitOptions) && ...
                isequaln(a.physical,b.physical) && isequaln(a.summaryFile,b.summaryFile) && ...
                (~isfield(a,'thicknessPolicy') || isequaln(a.thicknessPolicy,b.thicknessPolicy)) && ...
                (~isfield(a,'thicknessReferenceSourceIndex') || ...
                isequaln(a.thicknessReferenceSourceIndex,b.thicknessReferenceSourceIndex))
            left(end+1,1)=j;right(end+1,1)=k; %#ok<AGROW>
        end
    end
end
% Report both marginal intervals. No paired interval or significance test
% follows without a model of the dependence between signed directions.
pairs=table(indices(left),indices(right),directions.pooledTheta_Pa(right)-directions.pooledTheta_Pa(left), ...
    directions.pooledInterval95_Pa(left,:),directions.pooledInterval95_Pa(right,:), ...
    'VariableNames',{'leftCaseIndex','rightCaseIndex','rightMinusLeft_Pa','leftInterval95_Pa','rightInterval95_Pa'});
end

function path=persistFailedCase(study,family,exception,result)
% Store the error separately, retaining completed-stage evidence for partial
% success. Never overwrite a native result or an earlier failure record.
path=fullfile(study.figureFolder,"inversion_failure.mat");
assert(~isfile(path),'lamb:study:OutputExists','A failure record already exists.');
keys=["experimentId","subexperimentId","sampleId","excitationMode","period_us", ...
    "repetitions","conditionId","condition","scanAxisIndex","direction", ...
    "estimator","curve","fitFrequencySelection","fitFrequency_Hz", ...
    "fullBandReviewed","observationMask","thicknessPolicy","reduction", ...
    "thicknessReferenceSourceIndex","fitConfig","ae","physical","fitOptions", ...
    "review","summaryRelativeFile","resolvedSummaryRelativeFile", ...
    "outputRelativeFolder","resolvedOutputRelativeFolder", ...
    "resolvedOutputBase","outputTag"];
request=struct();
for name=keys
    if isfield(study,name),request.(name)=study.(name);end
end
[~,stackName,stackExt]=cellfun(@fileparts,{exception.stack.file}, ...
    'UniformOutput',false);
message=replace(string(exception.message),string(study.experimentRoot), ...
    "<experimentRoot>");
if isfield(study,'inversionsRoot')
    message=replace(message,string(study.inversionsRoot),"<inversionsRoot>");
end
failureRecord=struct('family',string(family),'request',request, ...
    'utcTime',datetime('now','TimeZone','UTC'), ...
    'errorId',string(exception.identifier), ...
    'errorMessage',message, ...
    'stackFunctions',string({exception.stack.name})', ...
    'stackFiles',string(strcat(stackName,stackExt))', ...
    'stackLines',[exception.stack.line]');
failureRecord.completedThrough="none";
failureRecord.nativeResultRelativeFile="";
failureRecord.nativeResultBase=study.resolvedOutputBase;
if ~isempty(result)
    failureRecord.completedThrough=result.completedThrough;
    if result.completedThrough=="persistence" && isfile(study.resultFile)
        failureRecord.nativeResultRelativeFile= ...
            fullfile(study.resolvedOutputRelativeFolder,"inversion.mat");
    end
end
folder=fileparts(path);
if ~isfolder(folder),mkdir(folder);end
staging=[tempname(char(folder)) '.mat'];
discardStaging=onCleanup(@()deleteIfPresent(staging)); %#ok<NASGU>
save(staging,'failureRecord','-v7.3');
publishWithoutOverwrite(staging,path);
end

function deleteIfPresent(file)
if isfile(file),delete(file);end
end
