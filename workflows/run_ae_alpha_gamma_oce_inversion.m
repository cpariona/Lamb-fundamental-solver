%% 1. USER CONFIGURATION
% Run each MATLAB Editor section in order. Change options here and rerun
% downstream sections; never average, repair or overwrite original OCE data.
% Match study.condition types to OCE's persisted acquisition_table; the
% maintained XLSX loader stores numeric Excel measurements as text.
% Override this preference with an explicit OCE_Workflow checkout root if needed.
oce_repository_root = string(getpref('LambFundamentalSolver','oceRepositoryRoot',''));
study = struct();
study.experimentRoot = ""; % Original experiment root
study.summaryFile = "";    % Optional root-relative override; default Results/<sub>/summary.mat
study.experimentId = "";
study.subexperimentId = "";
study.sampleId = "";
study.excitationMode = "Pulse";      % "Pulse" | "QH"
study.period_us = "";      % Literal Pulse period, "" for QH
study.repetitions = ["1","2","3"];
study.conditionId = "";
study.condition = struct(); % e.g. struct('added_mass_g', "9.053886") if stored as text
study.scanAxisIndex = 1;
study.direction = "left";  % "left" | "right" along one principal scan axis
study.estimator = "kf_ridge";
study.curve = "raw";       % "raw" | "smoothed"
study.fitFrequencySelection = "all"; % "all" | "interval" | "explicit"
study.fitFrequency_Hz = [];  % Hz: [low high] or physical requested frequencies
study.fullBandReviewed = false; % Set true only after reviewing the full fitted band

% AE alpha-gamma A0 native physical inputs (SI); OCE source thickness is per row.
% The scalar thickness_m is a non-operative reference under the OCE policy.
study.physical = struct('density_kgpm3', NaN, 'thickness_m', NaN);
study.review = struct( ...
    'thicknessSource', "", 'thicknessJustification', "", ...
    'densitySource', "", 'modelAssumptionsJustification', "");
study.fitOptions = struct(); % Native AE alpha-gamma SVD qualification settings
study.thicknessPolicy = "oce_directional_per_acquisition"; % or "explicit_constant_current_thickness" | "oce_reference_acquisition"
study.thicknessReferenceSourceIndex = NaN; % Only for scalar reference acquisition

% Conservative defaults: review data/physics before enabling a fit.
study.reuseOnly = true;      % false explicitly enables native fitting
study.saveResult = false;
study.showFigure = false;
study.exportFigure = false;
study.existingNativeResult = [];
study.existingAssembly = [];
study.plotTargetFrequency_Hz = []; % Pulse presentation only
study.displayLabel = "";
study.displaySubtitle = "";

%% 2. INITIALIZE LAMB AND OCE (MATLAB Editor Run Section)
% MATLAB may run sections from Temp; resolve the real open Editor file.
workflow_file = string(matlab.desktop.editor.getActiveFilename);
[~, active_name, active_ext] = fileparts(char(workflow_file));
if ismissing(workflow_file) || strlength(workflow_file) == 0 || ...
        ~strcmpi(string(active_name) + string(active_ext), "run_ae_alpha_gamma_oce_inversion.m")
    error('lamb:workflow:EditorFile', ...
        'Open run_ae_alpha_gamma_oce_inversion.m in MATLAB Editor and run this section.');
end
projectRoot = fileparts(fileparts(char(workflow_file)));
assert(isfile(fullfile(projectRoot, 'startup.m')), ...
    'lamb:workflow:RepositoryRoot', 'Lamb startup.m was not found.');
addpath(projectRoot);
startup;
addpath(fullfile(projectRoot, 'workflows', 'inversion'), '-end');
assert(strlength(string(oce_repository_root)) > 0 && ...
    isfile(fullfile(oce_repository_root, 'src', '+oce', '+results', ...
    'recoverSummaryObservations.m')), 'lamb:workflow:OceRepository', ...
    'Set oce_repository_root or the LambFundamentalSolver/oceRepositoryRoot MATLAB preference.');
addpath(fullfile(oce_repository_root, 'src'), '-end');
assertOceInversionProducerPath(oce_repository_root);
assert(~isempty(which('prepareOceInversionObservations')), ...
    'lamb:workflow:PreparationPath', 'Workflow preparation is not accessible.');

%% 3. RECOVER AND REVIEW ORIGINAL OBSERVATIONS (no fitting)
% Source/condition/repetition identities and original rows are retained.
if ~isfield(study,'estimator'),study.estimator="kf_ridge";end
assert(study.estimator=="kf_ridge",'The reviewed AE alpha-gamma study uses k-f observations.');
study=resolveOceInversionPaths(study,"AEAlphaGamma");
inputs=prepareOceInversionObservations(study);
assembly=inputs.assembly;observationReview=inputs.observationReview;
frequencySelectionMapping=inputs.frequencySelectionMapping;
graphicSamplingMapping=inputs.graphicSamplingMapping;
sourceMetadata=inputs.sourceMetadata;sourceFiles=inputs.sourceResultFiles;
inputHashes=inputs.inputHashes;
experimental=assembly.experimental;
frequency=experimental.frequency_Hz;validMask=experimental.validMask;
sourceIndex=observationReview.sourceIndex;bins=observationReview.sourceBinIndex;
repetitionId=observationReview.repetitionId;ridge=observationReview.ridgeValid;
interpolated=observationReview.interpolated;extrapolated=observationReview.extrapolated;
graphicRequested=zeros(0,1);
if study.excitationMode=="Pulse"&&study.showFigure
    graphicRequested=unique(graphicSamplingMapping.requestedFrequency_Hz,'stable');
end
disp(sourceMetadata);
disp(observationReview);
fprintf('Selected %d of %d original observations.\n', nnz(validMask), numel(validMask));
%% 4. REVIEW CURRENT AE ALPHA-GAMMA PHYSICAL INPUTS
[experimental,physical,review]=reviewOceInversionPhysics( ...
    study,assembly,observationReview,"AEAlphaGamma");
assembly.experimental=experimental;
study.physical=physical; % Keep review as derived output, not editable study input.

%% 5. RUN OR REUSE THE NATIVE AE ALPHA-GAMMA A0 FIT (explicit opt-in)
[nativeResult,reusedResult,physical]=fitOceInversionNative( ...
    study,assembly,experimental,physical,review,sourceFiles,"AEAlphaGamma");

%% 6. OPTIONAL PERSISTENCE (no overwrite)
inputs.assembly=assembly;
studyRecord=persistOceInversionStudy( ...
    study,inputs,nativeResult,physical,review,reusedResult,projectRoot,"AEAlphaGamma");
fprintf('AE alpha-gamma: %d selected rows; reused=%d; alpha=%.15g Pa; gamma=%.15g Pa; RMSE=%.15g Pa; accepted=%d\n', ...
    nnz(experimental.validMask),reusedResult,nativeResult.alpha_Pa, ...
    nativeResult.gamma_Pa,nativeResult.regressionRMSE_Pa,nativeResult.accepted);

%% 7. OPTIONAL VISUALIZATION (FIG and 300-dpi TIF)
[fig,figureEvidence,figurePaths]=renderOceInversionStudy( ...
    study,inputs,nativeResult,review,"AEAlphaGamma");
