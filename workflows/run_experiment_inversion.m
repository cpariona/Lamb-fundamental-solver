%% 1. USER CONFIGURATION
% Human-facing batch for previously processed OCE experiments.
% Inspect the discovered cases and native physics before enabling execution.
experiment_root = ""; % Full folder containing the experiment's Results/
inversions_root = ""; % Optional absolute root; default is beside OCE_Experiments
% Override this preference with an explicit OCE_Workflow checkout root if needed.
oce_repository_root = string(getpref('LambFundamentalSolver','oceRepositoryRoot',''));
subexperiments = "all"; % "all" or exact recorded subexperiment IDs
condition_keys = "strain_percent"; % Exact mechanical metadata field(s) to group; edit as needed
families = ["RayleighLamb","AEAlphaGamma"]; % optional: "mRLFE", "AcoustoelasticIOPHGO" (see inputs below)
repetitions = "all"; % "all" or exact recorded repetition IDs
scan_axes = "all"; % "all" or numeric scan axis indices
directions = ["left","right"]; % "all" or a subset
curve = "raw"; % "raw" | "smoothed"
fit_frequency_selection = "all"; % "all" | "interval" | "explicit" | "resolution_policy" (RL A0 and AE alpha-gamma, raw curve)
fit_frequency_hz = []; % [low high] or explicitly reviewed target Hz
full_band_reviewed = false; % Required when using "all"
plot_target_frequency_hz = []; % Optional Pulse display requests only
reduction = "native_rows"; % or "group_mean" for RL A0 and AE alpha-gamma; needs one thickness per case
thickness_policy = "oce_median_per_case"; % Default for batch; "oce_directional_per_acquisition" retains per-row thickness

% Shared material and separately reviewed current full geometry (SI).
% The batch median policy derives one scalar thickness from selected OCE acquisitions;
% the per-acquisition option instead uses each recorded directional thickness.
material = struct('density_kgpm3',NaN,'poisson_ratio',NaN);
geometry = struct('thickness_m',NaN);
density_source = "";
thickness_source = ""; % Used only when a constant thickness is reviewed
thickness_justification = "";
rl_mu_initial_guess_Pa = NaN;
rl_mu_bounds_Pa = [NaN NaN];
rl_fit_parameter_justification = "";
rl_model_assumptions_justification = "";
ae_alpha_gamma_model_assumptions_justification = "";
ae_alpha_gamma_fit_options = struct();

% mRLFE is opt-in: add "mRLFE" to families only after completing these inputs.
% Canonical SI names; every value is explicit (no native default is used).
% mRLFE has one scalar thickness: use thickness_policy "oce_median_per_case"
% or "explicit_constant" (then set fixedParams.thickness_m). Fluid properties
% and viscosity are researcher-supplied; branchName is "A0Like" or "S0Like".
mrlfe_fit_config = struct('branchName',"", 'freeParams',"mu_Pa", ...
    'fixedParams',struct('density_kgpm3',NaN,'thickness_m',NaN,'poisson_ratio',NaN, ...
        'etaS_Pas',NaN,'fluidDensity_kgpm3',NaN,'fluidSoundSpeed_mps',NaN), ...
    'initialGuess',struct('mu_Pa',NaN),'bounds',struct('mu_Pa',[NaN NaN]));
mrlfe_review = struct('thicknessSource',"",'thicknessJustification',"", ...
    'densitySource',"",'fluidSource',"",'fitParameterJustification',"", ...
    'modelAssumptionsJustification',"");

% Optional family "AcoustoelasticIOPHGO" (add it to families to enable). Canonical SI
% researcher inputs, no inferred values; official atlasA0 only (S0 is rejected).
% One reviewed scalar current thickness replaces the OCE thickness policy for this
% family. Move each free parameter (iop_Pa, mu_Pa, k1_Pa, k2) from fixedPhysical
% into initialGuess and bounds. Selected Hz must be at or above the native anchor.
ae = struct('branchName',"atlasA0",'executionProfile',"", ...
    'freeParams',strings(0,1), ...
    'fixedPhysical',struct('radius_m',NaN,'thickness_m',NaN,'iop_Pa',NaN, ...
        'mu_Pa',NaN,'k1_Pa',NaN,'k2',NaN,'density_kgpm3',NaN, ...
        'fluidDensity_kgpm3',NaN,'fluidBulkModulus_Pa',NaN), ...
    'initialGuess',struct(),'bounds',struct());
ae_review = struct('thicknessSource',"",'thicknessJustification',"", ...
    'densitySource',"",'radiusSource',"",'iopSource',"",'fluidSource',"", ...
    'fitParameterJustification',"",'modelAssumptionsJustification',"");

% Safe defaults: plan first, then enable an authorized new run.
run_batches = false;
reuse_only = false;
save_results = true;
export_figures = true;
continue_on_error = true;

%% 2. INITIALIZE AND DISCOVER OCE SOURCES
% Use maintained OCE recovery; never interpret PhaseSpeed.mat schemas here.
workflow_file = string(matlab.desktop.editor.getActiveFilename);
[~, active_name, active_ext] = fileparts(char(workflow_file));
assert(~ismissing(workflow_file) && ...
    string(active_name)+string(active_ext)=="run_experiment_inversion.m", ...
    'lamb:workflow:EditorFile', ...
    'Open this exact workflow in MATLAB Editor and use Run Section.');
repo_root = fileparts(fileparts(char(workflow_file)));
addpath(repo_root);
startup;
addpath(fullfile(repo_root,"workflows","inversion"),"-end");
config = struct( ...
    'experiment_root',experiment_root, 'inversions_root',inversions_root, ...
    'oce_repository_root',oce_repository_root, 'subexperiments',subexperiments, ...
    'condition_keys',condition_keys, 'families',families, ...
    'repetitions',repetitions, 'scan_axes',scan_axes, ...
    'directions',directions, 'curve',curve, ...
    'fit_frequency_selection',fit_frequency_selection, 'fit_frequency_hz',fit_frequency_hz, ...
    'full_band_reviewed',full_band_reviewed, 'plot_target_frequency_hz',plot_target_frequency_hz, ...
    'reduction',reduction, 'thickness_policy',thickness_policy, 'material',material, ...
    'geometry',geometry, 'density_source',density_source, ...
    'thickness_source',thickness_source, 'thickness_justification',thickness_justification, ...
    'rl_mu_initial_guess_Pa',rl_mu_initial_guess_Pa, 'rl_mu_bounds_Pa',rl_mu_bounds_Pa, ...
    'rl_fit_parameter_justification',rl_fit_parameter_justification, 'rl_model_assumptions_justification',rl_model_assumptions_justification, ...
    'ae_alpha_gamma_model_assumptions_justification',ae_alpha_gamma_model_assumptions_justification, 'ae_alpha_gamma_fit_options',ae_alpha_gamma_fit_options, ...
    'mrlfe_fit_config',mrlfe_fit_config, 'mrlfe_review',mrlfe_review);
if any(families == "AcoustoelasticIOPHGO")
    config.ae = ae;
    config.ae_review = ae_review;
end
plans = buildOceInversionPlans(config);

%% 3. PREVIEW REVIEWED CASES AND OUTPUT DESTINATIONS
% No fitting or writes. Inspect original condition values in each case.
for k = 1:numel(families)
    plan = plans{k};
    preview = runOceInversionBatch(plan,families(k));
    fitted_rows = "native_rows"; % mRLFE and AE IOP/HGO always fit the original rows
    if isfield(plan.cases,'reduction'), fitted_rows = plan.cases(1).reduction; end
    fprintf('\n%s: %d planned inversions, reduction = %s\n', ...
        families(k),height(preview.report),fitted_rows);
    disp(preview.report);
    for j = 1:numel(plan.cases)
        fprintf('Case %d: %s | %s | %s | reps: %s\n',j, ...
            plan.cases(j).subexperimentId, ...
            plan.cases(j).conditionId, ...
            plan.cases(j).direction, ...
            strjoin(string(plan.cases(j).repetitions),","));
        disp(plan.cases(j).condition);
    end
end

%% 4. EXECUTE ONLY AFTER EXPLICIT REVIEW
batch_outputs = cell(numel(families),1);
if ~run_batches
    disp("Dry-run complete. Review the cases and set run_batches=true to execute.");
else
    recovery = []; % One active summary; source hashes are checked for every case.
    for k = 1:numel(families)
        plan = plans{k};
        plan.execute = true;
        plan.reuseOnly = reuse_only;
        plan.saveResult = save_results;
        plan.exportFigure = export_figures;
        plan.continueOnError = continue_on_error;
        [batch_outputs{k},recovery] = runOceInversionBatch(plan,families(k),recovery);
        disp(batch_outputs{k}.report);
    end
    recovery = []; % Release source products after this explicitly executed batch.
end

%% 5. COMPARE RAYLEIGH-LAMB AND AE ALPHA-GAMMA ON THE SAME GROUP MEANS
% Runs only after group_mean fits of both families. RMSE in m/s is reported only
% when both models predict every mean. It is not a model-selection rule.
if run_batches && reduction=="group_mean" && all(ismember(["RayleighLamb","AEAlphaGamma"],families))
    rl = batch_outputs{families=="RayleighLamb"};
    alpha_gamma = batch_outputs{families=="AEAlphaGamma"};
    comparisons = cell(height(rl.report),1);
    for j = 1:numel(comparisons)
        if any([rl.report.status(j),alpha_gamma.report.status(j)]~="completed")
            fprintf('Case %d is not compared: a fit did not complete.\n',j);
            continue;
        end
        comparisons{j} = compareOceGroupMeanFits(rl.results{j},alpha_gamma.results{j});
        disp(comparisons{j}.models);
        compared = rl.cases{j};
        recorded_mode = compared.excitationMode;
        if recorded_mode=="Pulse", recorded_mode = "Pulse "+compared.period_us+" us"; end
        label = [compared.sampleId+" | "+compared.subexperimentId+" | "+compared.conditionId; ...
            recorded_mode+" | axis "+compared.scanAxisIndex+" "+compared.direction];
        if ~export_figures
            plotGroupMeanModelComparison(comparisons{j},label);
            continue;
        end
        comparison_file = fullfile(compared.figureFolder,"rl_ae_alpha_gamma_comparison");
        if any(isfile(comparison_file+[".fig",".tif"]))
            fprintf('Case %d: the existing comparison figure is kept.\n',j);
            continue;
        end
        comparison_figure = plotGroupMeanModelComparison(comparisons{j},label,'Visible',"off");
        try
            saveInverseFigure(comparison_figure,compared.figureFolder,"rl_ae_alpha_gamma_comparison");
        catch export_error
            close(comparison_figure);
            rethrow(export_error);
        end
        close(comparison_figure);
    end
end
