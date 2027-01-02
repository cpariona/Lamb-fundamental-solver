function [studyRecord,statisticalReport] = persistOceInversionStudy(study, inputs, nativeResult, physics, review, reused, projectRoot, family)
%PERSISTOCEINVERSIONSTUDY Save full reviewed request with current source hashes.
studyRecord=struct();
statisticalReport=[];
policy=isfield(inputs,'selectionPolicy');
reduction="native_rows";
if isfield(study,'reduction'),reduction=string(study.reduction);end
rlGroupMean=family=="RayleighLamb" && reduction=="group_mean";
hasStatistics=rlGroupMean || (policy && family=="AEAlphaGamma");
if reused && ~policy && isfile(study.resultFile) && ...
        (study.saveResult || isempty(study.existingNativeResult)) && ...
        ismember('studyRecord',who('-file',char(study.resultFile)))
    saved=load(study.resultFile,'studyRecord');
    assert(~isfield(saved.studyRecord,'selectionPolicy'), ...
        'lamb:study:RequestMismatch','The archived selection policy differs.');
end
if policy || rlGroupMean
    if reused && isfile(study.resultFile)
        names={'studyRecord','observationReview','assembly','review','nativeResult'};
        if hasStatistics,names{end+1}='statisticalReport';end
        saved=load(study.resultFile,names{:});
        same=all(isfield(saved,names)) && isequaln(saved.nativeResult,nativeResult) && ...
            isfield(saved.studyRecord,'selectionPolicy')==policy && ...
            isfield(saved.studyRecord.selection,'reduction') && ...
            saved.studyRecord.selection.reduction==reduction && ...
            isequaln(saved.observationReview,inputs.observationReview);
        if policy
            same=same && saved.studyRecord.selectionPolicy==inputs.selectionPolicy && ...
                isequaln(saved.studyRecord.guardBySource,inputs.guardBySource) && ...
                isequaln(saved.assembly,inputs.assembly);
        end
        assert(same,'lamb:study:RequestMismatch', ...
            'Archived policy or group-mean results require the same policy, reduction and original rows.');
        assertOceInversionReviewMatch(saved.review,review);
        if hasStatistics,statisticalReport=saved.statisticalReport;end
    elseif hasStatistics
        assert(~study.reuseOnly,'lamb:study:RequestMismatch', ...
            'Reuse-only statistics require a matching archived report.');
        if rlGroupMean
            statisticalReport=evaluateOceRlGroupMeanStatistics(inputs.assembly, ...
                inputs.observationReview,nativeResult,study.excitationMode,physics);
        else
            statisticalReport=evaluateOceAlphaGammaStatistics(inputs.assembly,inputs.observationReview, ...
                nativeResult,study.excitationMode,review,reduction);
        end
    end
end
if ~study.saveResult,return;end
studyRecord=oceInversionProvenance(inputs.inputHashes.path,projectRoot);
assert(isequal(studyRecord.inputFiles,inputs.inputHashes), ...
    'lamb:study:InputsChanged','A source input changed since OCE recovery.');
% Portable manifest is relative to the experiment root. Keep unmodified
% native OCE lineage in assembly; it may contain producer-supplied references.
studyRecord.inputFiles.path=relativeSourcePaths( ...
    studyRecord.inputFiles.path,study.experimentRoot);
studyRecord.pathBase="experimentRoot";
studyRecord.code.Lamb=rmfield(studyRecord.code.Lamb,'root');
studyRecord.code.OCE=rmfield(studyRecord.code.OCE,'root');
names={'experimentId','subexperimentId','sampleId','excitationMode','period_us', ...
    'repetitions','conditionId','condition','scanAxisIndex','direction','estimator', ...
    'curve','fitFrequencySelection','fitFrequency_Hz','fullBandReviewed', ...
    'plotTargetFrequency_Hz'};
selection=struct();
for k=1:numel(names)
    name=names{k};
    if isfield(study,name),selection.(name)=study.(name);end
end
selection.summaryRelativeFile=study.resolvedSummaryRelativeFile;
selection.outputRelativeFolder=study.resolvedOutputRelativeFolder;
if study.resolvedOutputBase=="inversionsRoot"
    % Keep the external storage anchor machine-local, but preserve the
    % logical base needed to resolve this relative destination on replay.
    selection.outputBase="inversionsRoot";
end
if isfield(study,'thicknessPolicy'),selection.thicknessPolicy=study.thicknessPolicy;end
if isfield(study,'thicknessReferenceSourceIndex')
    selection.thicknessReferenceSourceIndex=study.thicknessReferenceSourceIndex;
end
if study.excitationMode=="Pulse"&&study.showFigure
    selection.plotTargetFrequency_Hz= ...
        unique(inputs.graphicSamplingMapping.requestedFrequency_Hz,'stable');
end
if policy || reduction=="group_mean",selection.reduction=reduction;end
studyRecord.selection=selection;
if policy
    % inputFiles and code.Lamb already identify the sources and the shared
    % solver/workflow revision; guards refer to the original assembly order.
    studyRecord.selectionPolicy=inputs.selectionPolicy;
    studyRecord.guardBySource=inputs.guardBySource;
end
studyRecord.numericallyReused=reused;
studyRecord.modelFamily=string(family);
studyRecord.maskPolicy="source_quality_and_frequency";
if isfield(study,'observationMask')&&~isempty(study.observationMask)
    studyRecord.maskPolicy="explicit_observation_mask";
end
if isfile(study.resultFile)
    assert(reused,'lamb:study:OutputExists', ...
        'Refusing to overwrite an existing inversion MAT.');
    saved=load(study.resultFile,'studyRecord','nativeResult','review');
    assert(isfield(saved,'nativeResult') && isequaln(saved.nativeResult,nativeResult), ...
        'lamb:study:HistoricalNativeMismatch', ...
        'A reused output MAT must contain the exact native result being returned.');
    assert(isfield(saved,'studyRecord') && ...
        isfield(saved.studyRecord,'inputFiles') && ...
        isequal(saved.studyRecord.inputFiles,studyRecord.inputFiles), ...
        'lamb:study:HistoricalInputMismatch', ...
        'An existing result can be reused only with matching source file hashes.');
    assert(isfield(saved,'review'),'lamb:study:HistoricalReviewMissing', ...
        'An archived native MAT requires its original scientific review.');
    assertOceInversionReviewMatch(saved.review,review);
    % Preserve the original MAT and historic selection metadata byte-for-byte.
    studyRecord=saved.studyRecord;
    studyRecord=normalizeHistoricSelection(studyRecord);
    return
end
assembly=inputs.assembly;observationReview=inputs.observationReview;
frequencySelectionMapping=inputs.frequencySelectionMapping;
graphicSamplingMapping=inputs.graphicSamplingMapping;
if family~="AEAlphaGamma"
    % RL native request, mRLFE canonical-SI request, or AE researcher SI
    % inputs plus native request.
    fitConfig=physics;
else
    physical=physics;
end
folder=fileparts(study.resultFile);
if ~isfolder(folder),mkdir(folder);end
% Whole-variable readers need no HDF5 hierarchy. Compress the unchanged
% payload as MAT v7; retain v7.3 for variables at its 2-GiB size boundary.
variables=whos('studyRecord','nativeResult','assembly','fitConfig','physical','statisticalReport', ...
    'review','observationReview','frequencySelectionMapping','graphicSamplingMapping');
matVersion='-v7';
if any([variables.bytes]>=2^31),matVersion='-v7.3';end
% Save to a unique staging file beside the destination so a failed or partial
% save never leaves a final inversion.mat; publish only after it succeeds.
staging=[tempname(char(folder)) '.mat'];
discardStaging=onCleanup(@()deleteIfPresent(staging)); %#ok<NASGU>
extra={};
if hasStatistics,extra={'statisticalReport'};end
if family=="AEAlphaGamma"
    save(staging,'studyRecord','nativeResult','assembly','physical','review', ...
        'observationReview','frequencySelectionMapping','graphicSamplingMapping',extra{:},matVersion);
else
    save(staging,'studyRecord','nativeResult','assembly','fitConfig','review', ...
        'observationReview','frequencySelectionMapping','graphicSamplingMapping',extra{:},matVersion);
end
publishWithoutOverwrite(staging,study.resultFile);
end


function deleteIfPresent(file)
if isfile(file),delete(file);end
end


function record=normalizeHistoricSelection(record)
% In-memory interpretation only; never rewrite historical MAT metadata.
if ~isfield(record,'selection'),return;end
selection=record.selection;
aliases=["mode","excitationMode"; ...
    "frequencySelection","fitFrequencySelection"; ...
    "frequency_Hz","fitFrequency_Hz"; ...
    "graphicRequestedFrequency_Hz","plotTargetFrequency_Hz"];
for j=1:size(aliases,1)
    previous=char(aliases(j,1));current=char(aliases(j,2));
    if isfield(selection,previous)
        assert(~isfield(selection,current), ...
            'lamb:study:AmbiguousHistoricalSelection', ...
            'Historical and canonical selection names must not conflict.');
        selection.(current)=selection.(previous);
        selection=rmfield(selection,previous);
    end
end
record.selection=selection;
end

function relative=relativeSourcePaths(paths,root)
% Relativize input hashes only after verifying the on-disk source bytes.
root=replace(string(root),char(92),"/");
if endsWith(root,"/"),root=extractBefore(root,strlength(root));end
relative=replace(string(paths),char(92),"/");
prefix=root+"/";
for i=1:numel(relative)
    assert(startsWith(lower(relative(i)),lower(prefix)), ...
        'lamb:study:ExternalInputPath', ...
        'A source used for the inversion lies outside the experiment root.');
    relative(i)=extractAfter(relative(i),strlength(prefix));
    assert(strlength(relative(i))>0 && ...
        ~any(ismember(split(relative(i),"/"),["..","."])), ...
        'lamb:study:ExternalInputPath','Source reference cannot escape the experiment.');
end
end
