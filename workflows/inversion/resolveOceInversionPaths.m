function study = resolveOceInversionPaths(study, family)
%RESOLVEOCEINVERSIONPATHS Resolve source-relative inputs and rooted outputs.
% Outputs go to study.inversionsRoot when supplied, otherwise to OCE_Inversions
% beside OCE_Experiments. An experiment outside OCE_Experiments keeps them
% under its own Results folder.
family=string(family);
assert(isscalar(family)&&any(family==["RayleighLamb","mRLFE","AEAlphaGamma","AcoustoelasticIOPHGO"]), ...
    'lamb:study:ModelFamily', ...
    'Select RayleighLamb, mRLFE, AEAlphaGamma or AcoustoelasticIOPHGO.');
policy=isfield(study,'fitFrequencySelection') && study.fitFrequencySelection=="resolution_policy";
groupMean=false;
if isfield(study,'reduction')
    assert(isscalar(string(study.reduction)) && ...
        any(string(study.reduction)==["native_rows","group_mean"]), ...
        'lamb:study:AlphaGammaReduction','Select native_rows or group_mean.');
    groupMean=study.reduction=="group_mean";
end
if policy || groupMean
    rayleighLambA0=family=="RayleighLamb" && string(study.fitConfig.branchName)=="A0";
    assert((family=="AEAlphaGamma" || rayleighLambA0) && study.estimator=="kf_ridge", ...
        'lamb:study:AlphaGammaPolicy', ...
        'Resolution policy and group means require an AE alpha-gamma or Rayleigh-Lamb A0 k-f study.');
    % AE alpha-gamma policy statistics always use group means. Rayleigh-Lamb
    % needs one thickness only when the fit itself uses them.
    assert((rayleighLambA0 && ~groupMean) || ~isfield(study,'thicknessPolicy') || ...
        study.thicknessPolicy~="oce_directional_per_acquisition", ...
        'lamb:study:AlphaGammaGroupThickness','Pooled speed estimates require one reviewed case thickness.');
end
if policy
    assertOceAlphaGammaPolicyCurve(study);
end
root=string(study.experimentRoot);
assert(isscalar(root)&&~ismissing(root)&&strlength(strtrim(root))>0&&isfolder(root), ...
    'lamb:study:ExperimentRoot','Supply an existing experiment root.');
sub=safePart(study.subexperimentId);
if isfield(study,'summaryRelativeFile') && ...
        strlength(string(study.summaryRelativeFile))>0
    summaryRel=safeRelative(study.summaryRelativeFile);
elseif isfield(study,'resolvedSummaryRelativeFile') && ...
        isfield(study,'resolvedSubexperimentId') && ...
        string(study.resolvedSubexperimentId)==sub
    % Batch preflight and execution share this reviewed relative reference.
    summaryRel=safeRelative(study.resolvedSummaryRelativeFile);
elseif ~isfield(study,'resolvedSummaryRelativeFile') && ...
        isfield(study,'summaryFile') && strlength(string(study.summaryFile))>0
    summaryRel=safeRelative(study.summaryFile);
else
    summaryRel=fullfile("Results",sub,"summary.mat");
end
study.resolvedSubexperimentId=sub;
study.resolvedSummaryRelativeFile=summaryRel;
study.summaryFile=fullfile(root,summaryRel);
if ~isfield(study,'outputTag'),study.outputTag="";end
tag=string(study.outputTag);
if strlength(tag)>0
    tag=safePart(tag);
else
    period="";
    if study.excitationMode=="Pulse",period="_"+safePart(study.period_us)+"us";end
    tag=safePart(study.excitationMode+period+"_"+study.conditionId+ ...
        "_axis"+string(study.scanAxisIndex)+"_"+study.direction);
end
outputRoot=defaultOceInversionsRoot(root);
if isfield(study,'inversionsRoot') && ~isempty(study.inversionsRoot)
    outputRoot=string(study.inversionsRoot);
    assert(isscalar(outputRoot)&&~ismissing(outputRoot)&& ...
        strlength(strtrim(outputRoot))>0, ...
        'lamb:study:InversionsRoot', ...
        'inversionsRoot must be a nonempty absolute folder path.');
    normalized=replace(outputRoot,char(92),"/");
    isAbsolute=startsWith(normalized,"/") || ...
        ~isempty(regexp(char(normalized),'^[A-Za-z]:/','once'));
    assert(isAbsolute,'lamb:study:InversionsRoot', ...
        'inversionsRoot must be an absolute folder path.');
end
if outputRoot==""
    outputRoot=root;
    study.resolvedOutputBase="experimentRoot";
else
    study.resolvedOutputBase="inversionsRoot";
    experimentPath=replace(root,char(92),"/");
    while endsWith(experimentPath,"/") && strlength(experimentPath)>1
        experimentPath=extractBefore(experimentPath,strlength(experimentPath));
    end
    [~,folderName,suffix]=fileparts(char(experimentPath));
    experimentFolder=safePart([folderName suffix]);
end
if ~isfield(study,'outputRelativeFolder')||strlength(string(study.outputRelativeFolder))==0
    if study.resolvedOutputBase=="inversionsRoot"
        caseParent=fullfile(experimentFolder,sub);
    else
        caseParent=fullfile("Results",sub,"Inversions");
    end
    destination=fullfile(caseParent,family,tag);
    resultFolder=destination;
    if family=="AEAlphaGamma" && ~isfile(fullfile(outputRoot,destination,"inversion.mat"))
        % MAT files saved while this model was named Plate are read in place.
        archived=fullfile(caseParent,"Plate",tag);
        if isfile(fullfile(outputRoot,archived,"inversion.mat")),resultFolder=archived;end
    end
else
    destination=safeRelative(study.outputRelativeFolder);
    resultFolder=destination;
end
study.resolvedOutputRelativeFolder=resultFolder;
study.resultFile=fullfile(outputRoot,resultFolder,"inversion.mat");
study.figureFolder=fullfile(outputRoot,destination);
study.figureName="inversion";
for folder=[string(fileparts(study.resultFile)),string(study.figureFolder)]
    assert(~isInsideRepository(folder),'lamb:study:InversionsRoot', ...
        'Keep inversion results outside the Lamb repository.');
end
% Never allow accidental study overwrites. This is checked again at saving.
end

function value=safePart(value)
value=string(value);
assert(isscalar(value)&&~ismissing(value)&& ...
    ~isempty(regexp(char(value),'^[A-Za-z0-9][A-Za-z0-9_.-]*$','once'))&& ...
    ~endsWith(value,"."), ...
    'lamb:study:UnsafeOutputPath','An output identity contains unsafe characters.');
end

function value=safeRelative(value)
value=string(value);
assert(isscalar(value)&&~ismissing(value)&&strlength(value)>0, ...
    'lamb:study:UnsafeOutputPath','A nonempty relative path is required.');
% Validate both separator conventions, including on a non-Windows runner.
normalized=replace(value,char(92),"/");
parts=split(normalized,"/");
assert(~startsWith(normalized,"/")&&~contains(normalized,":")&& ...
    all(parts~=""&parts~="."&parts~=".."), ...
    'lamb:study:UnsafeOutputPath','Output and summary paths must be root-relative.');
for part=parts(:)'
    safePart(part);
end
value=fullfile(parts{:});
end
