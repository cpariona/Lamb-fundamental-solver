function [nativeResult, reused, physics] = fitOceInversionNative(study, assembly, experimental, physics, review, sourceFiles, family)
%FITOCEINVERSIONNATIVE Reuse exact requests or delegate to native family fitting.
% Families: "RayleighLamb", "mRLFE" (canonical SI physics translated here to the
% native names), "AcoustoelasticIOPHGO" (physics.native) and "AEAlphaGamma".
% No estimation of bandwidth, weights, model support or material parameters.
family=string(family);
existing=study.existingNativeResult;
existingAssembly=study.existingAssembly;
if isempty(existing)&&isfile(study.resultFile)
    saved=load(study.resultFile,'nativeResult','assembly');
    existing=saved.nativeResult;existingAssembly=saved.assembly;
end
reused=false;
groupMean=any(family==["AEAlphaGamma","RayleighLamb"]) && ...
    isfield(study,'reduction') && study.reduction=="group_mean";
if groupMean
    [experimental,groupMap]=reduceOceAlphaGammaGroups(assembly,experimental.validMask,@mean);
    if family=="RayleighLamb" && isfield(experimental,'independentFrequencyGroupId')
        experimental=rmfield(experimental,'independentFrequencyGroupId'); % AE alpha-gamma coverage input only.
    end
end
fitOptions=struct();
if family=="AEAlphaGamma"
    fitOptions=study.fitOptions;
    if isempty(fieldnames(fitOptions)) && ~isempty(existing) && ...
            isfield(existing,'options')
        fitOptions=existing.options;
    end
end
if ~isempty(existing)&&~isempty(existingAssembly)
    if isfield(existingAssembly,'sourceResultFiles')
        recordedFiles=string(existingAssembly.sourceResultFiles(:));
    else
        recordedFiles=string({existingAssembly.lineage.resultFile})';
    end
    same=isequal(recordedFiles,string(sourceFiles(:)))|| ...
        (isempty(study.existingNativeResult)&&sameMovedSources(study,recordedFiles,string(sourceFiles(:))));
    same=same && (isfield(existingAssembly,'groupMap')==groupMean);
    if groupMean
        % Equal means do not prove equal original rows.
        same=same && isequaln(existingAssembly.groupMap,groupMap) && ...
            isequaln(existingAssembly.experimental,assembly.experimental);
    end
    if family~="AEAlphaGamma"
        % Exact native request, including the unchanged observations and fixed mask.
        % The builders validate without optimizing.
        if family=="RayleighLamb"
            nativeProblem=lamb.fitting.rayleigh_lamb.rlBuildFitProblem(experimental,physics);
            modelFamily="rayleigh_lamb";
        elseif family=="mRLFE"
            nativeProblem=lamb.fitting.mrlfe.mrlfeBuildFitProblem( ...
                experimental,translateOceMrlfeConfig(physics));
            modelFamily="mrlfe";
        else
            nativeProblem=lamb.fitting.acoustoelastic_iop_hgo.aeBuildFitProblem( ...
                experimental,physics.native);
            modelFamily="acoustoelastic_iop_hgo";
        end
        effective=rmfield(nativeProblem,{'evaluateModel','residualFunction','objectiveFunction'});
        same=same&&string(existing.modelFamily)==modelFamily&& ...
            isequaln(existing.problem,effective);
        if study.excitationMode=="QH"&&study.estimator=="kf_ridge"
            % Optional assembly fields must match exactly, including presence.
            same=same&&sameOptionalField(existingAssembly,assembly,'physicalFrequency_Hz')&& ...
                sameOptionalField(existingAssembly,assembly,'requestedTargetFrequency_Hz')&& ...
                sameLineageBins(existingAssembly,assembly);
        end
    else
        same=same&&isequaln(existing.physical,physics)&&isequaln(existing.options,fitOptions);
        for name=string(fieldnames(experimental))'
            same=same&&isfield(existing.experimental,name)&& ...
                isequaln(existing.experimental.(name),experimental.(name));
        end
        if study.excitationMode=="QH"
            same=same&&isequaln(existingAssembly.physicalFrequency_Hz,assembly.physicalFrequency_Hz)&& ...
                isequaln(existingAssembly.requestedTargetFrequency_Hz,assembly.requestedTargetFrequency_Hz);
        elseif ~groupMean
            same=same&&~isfield(existing.experimental,'independentFrequencyGroupId');
        end
    end
    if same,nativeResult=existing;reused=true;end
end
assert(reused||~study.reuseOnly,'lamb:study:RequestMismatch', ...
    ['No identical native result from the current solver: review mask, ' ...
    'configuration and solver revision before enabling a new fit.']);
if ~reused
    if family=="RayleighLamb"
        nativeResult=lamb.fitting.rayleigh_lamb.rlFitDispersionData(experimental,physics);
    elseif family=="mRLFE"
        nativeResult=lamb.fitting.mrlfe.mrlfeFitDispersionData( ...
            experimental,translateOceMrlfeConfig(physics));
    elseif family=="AcoustoelasticIOPHGO"
        nativeResult=lamb.fitting.acoustoelastic_iop_hgo.aeFitDispersionData( ...
            experimental,physics.native);
    elseif study.excitationMode=="QH" && ~groupMean
        outcome=fitOceQhAlphaGamma(assembly,physics,review,fitOptions);
        nativeResult=outcome.nativeResult;
    else
        nativeResult=lamb.fitting.acoustoelastic_alpha_gamma.aeAlphaGammaFitDispersion( ...
            experimental,physics,fitOptions);
    end
end
assert(isequal(nativeResult.validMask,experimental.validMask), ...
    'lamb:study:NativeMask','Native result must retain the reviewed mask.');
if family~="AEAlphaGamma"
    assert(isequaln(nativeResult.frequency_Hz,experimental.frequency_Hz)&& ...
        isequaln(nativeResult.Cp_exp_mps,experimental.Cp_mps), ...
        'lamb:study:NativeRows','%s must retain the requested observation rows.',family);
end
end

function tf=sameMovedSources(study,recordedFiles,sourceFiles)
% Moving an experiment changes only its absolute paths: the saved record must
% prove the same experiment, relative paths and bytes, or the sources differ.
% Persistence compares absolute paths for resolution_policy, so it is excluded.
tf=false;
if isfield(study,'fitFrequencySelection')&&study.fitFrequencySelection=="resolution_policy",return;end
try
    if ~ismember('studyRecord',who('-file',char(study.resultFile))),return;end
    saved=load(study.resultFile,'studyRecord');
    inputFiles=saved.studyRecord.inputFiles;
    if ~isequal(string(saved.studyRecord.selection.experimentId),string(study.experimentId))|| ...
            numel(recordedFiles)~=numel(sourceFiles)
        return
    end
    root=strip(replace(string(study.experimentRoot),char(92),"/"),'right',"/")+"/";
    recordedFiles=replace(recordedFiles,char(92),"/");
    listedPaths=replace(string(inputFiles.path),char(92),"/");
    if numel(unique(listedPaths))~=numel(listedPaths),return;end
    for k=1:numel(sourceFiles)
        current=replace(sourceFiles(k),char(92),"/");
        if ~startsWith(current,root,'IgnoreCase',true),return;end
        relative=extractAfter(current,strlength(root));
        row=find(listedPaths==relative);
        if ~isscalar(row)||~endsWith(recordedFiles(k),"/"+relative),return;end
        hashed=oceInversionProvenance(sourceFiles(k),"",false);
        if ~isequal(hashed.inputFiles.sha256,string(inputFiles.sha256(row))),return;end
    end
    tf=true;
catch
    % An unreadable record or source proves nothing.
end
end

function tf=sameOptionalField(a,b,name)
hasA=isfield(a,name);hasB=isfield(b,name);
tf=hasA==hasB&&(~hasA||isequaln(a.(name),b.(name)));
end

function tf=sameLineageBins(a,b)
hasA=isfield(a,'lineage')&&isfield(a.lineage,'binIndex');
hasB=isfield(b,'lineage')&&isfield(b.lineage,'binIndex');
tf=hasA==hasB&&(~hasA||isequal([a.lineage.binIndex],[b.lineage.binIndex]));
end
