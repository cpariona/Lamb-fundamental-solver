# Human research workflows

`workflows/` contains the maintained MATLAB Editor scripts for applying native
Lamb inverse models to reviewed OCE acquisitions. Callable functions live in
`workflows/inversion/`. Both are **opt-in**: ordinary `startup`
intentionally does not add workflows to the path.

| Open in MATLAB Editor | Scientific fitting owner |
| --- | --- |
| [run_rl_oce_inversion.m](run_rl_oce_inversion.m) | Rayleigh–Lamb A0/S0, native nonlinear fitting |
| [run_mrlfe_oce_inversion.m](run_mrlfe_oce_inversion.m) | Fluid-loaded mRLFE A0Like/S0Like, native nonlinear fitting |
| [run_ae_alpha_gamma_oce_inversion.m](run_ae_alpha_gamma_oce_inversion.m) | AE-αγ A0, native linear SVD fitting |
| [run_ae_iop_hgo_oce_inversion.m](run_ae_iop_hgo_oce_inversion.m) | Acoustoelastic IOP/HGO `atlasA0`, native nonlinear fitting |
| [run_experiment_inversion.m](run_experiment_inversion.m) | Experiment-wide batch of the selected families, each with its native fitting |

## Run Section procedure

1. Open **one of the actual workflow files** in MATLAB Editor, not a copied
   command-window section or temporary `.m` file.
2. Execute **section 1** to initialize editable `study` options; review the
   OCE checkout root and set the persisted OCE experiment root/summary path.
   Inspect the exact experiment/subexperiment/sample/repetition/condition IDs in
   the original acquisition log. Numeric condition keys use their exact saved
   `double` values; Pulse periods are literal recorded text.
3. Execute **section 2** to initialize Lamb, the opt-in inversion workflow path,
   and OCE recovery. This deliberately uses
   `matlab.desktop.editor.getActiveFilename`, not `mfilename('fullpath')`.
4. Execute **section 3** to recover the original OCE observations, then
   **section 4** to inspect `sourceMetadata`, `observationReview`, selected
   rows and original masks. In AE-αγ, the review output is printed in section 3
   and section 4 reviews physical inputs.
5. Populate the model-specific physical configuration and review justifications.
   Rayleigh–Lamb defaults to `study.thicknessPolicy="oce_directional_per_acquisition"`:
   its native fitter uses OCE's exact signed-direction thickness for each
   observation, retaining one acquisition thickness across Pulse frequency bins
   and each original QH thickness independently. Missing recorded thickness
   is an error; no median or average is substituted. `"explicit_constant"`
   permits a separately reviewed scalar alternative. AE-αγ
   now defaults to that same OCE directional policy: each original
   observation contributes its own current full `h_i` to the native
   `q_i=pi*f_i*h_i/Cp_i`, while one pair of `alpha,gamma` remains shared
   for the reviewed physical condition/direction. The former fixed-height
   behavior remains available with
   `study.thicknessPolicy="explicit_constant_current_thickness"` and
   `study.physical.thickness_m`. Alternatively,
   `"oce_reference_acquisition"` and
   `study.thicknessReferenceSourceIndex` select exactly one OCE geometry
   as a constant reference. No native SVD weighting, frequency grouping or
   numerical-acceptance criteria are changed.
   **Do not treat numeric acceptance as experimental model validation.**
   In both human MATLAB Editor workflows, setting
   `study.fitFrequencySelection="all"` requires explicitly setting
   `study.fullBandReviewed=true` after reviewing the band. This does not
   certify A0 purity or bypass the fixed observation mask.
   **mRLFE** ([run_mrlfe_oce_inversion.m](run_mrlfe_oce_inversion.m)) uses
   one scalar current full thickness for the whole joint fit:
   `study.thicknessPolicy` must be `"oce_median_per_case"` (median of one OCE
   directional thickness per selected acquisition) or `"explicit_constant"`
   (then `fixedParams.thickness_m`). Per-acquisition thickness is rejected and
   never averaged implicitly. Every physical input is a reviewed canonical SI
   value, either fixed or free with an initial guess and bounds: `mu_Pa`,
   `etaS_Pas`, `density_kgpm3`, `thickness_m`, `poisson_ratio`,
   `fluidDensity_kgpm3`, `fluidSoundSpeed_mps`. Thickness and fluid properties
   are always fixed; no native default fills a missing value, and native names
   (`mu`, `rho`, `nu`, ...) are not accepted alongside them.
   `translateOceMrlfeConfig` maps them to the unchanged native symbols at the
   fitting boundary. The public mRLFE forward solver requires positive, finite, strictly
   ascending Hz. The fitting interface preserves the full OCE observations,
   including explicitly excluded DC and repeated or unordered positive Hz:
   it evaluates unique positive Hz in ascending order, then maps predictions
   back to every original row. Excluded nonpositive/nonfinite rows are not
   evaluated, and invalid selected rows are rejected. Repetitions are not
   averaged and each selected observation contributes its own residual.
   Native mRLFE support (including `0.49 <= nu < 0.5` for a free Poisson
   ratio) stays with its fitting owner.
   **A returned mRLFE fit is not an experimental validity claim**: the
   model-assumption justification is researcher-supplied and neither fit
   success nor RMSE certifies mode identity, fluid-loading or support.
6. Fitting is disabled by default (`study.reuseOnly=true`). Only after
   inspecting the request set `study.reuseOnly=false` in the workspace, then
   run the corresponding fit section (RL and mRLFE section 6; AE-αγ section 5).
7. Saving MAT and exporting FIG/TIF are independently disabled by default.
   When enabled, paths are automatically resolved under `OCE_Inversions`
   (see next section); absolute per-case paths are not accepted as overrides.
   Optional `study.displayLabel` and `study.displaySubtitle` override
   figure text only when nonempty. Otherwise, the workflow builds a label
   from sample/subexperiment/signed direction and leaves native model-specific
   title/subtitle defaults in place. Source material and model-assumption
   references remain mandatory.

Rayleigh-Lamb A0 and AE-αγ k-f studies also accept the opt-in
`study.fitFrequencySelection="resolution_policy"` and `study.reduction="group_mean"`.
In `run_experiment_inversion.m` they are `fit_frequency_selection` and `reduction`;
with `group_mean` fits of both families, its section 5 compares the two models in m/s.
Section 3 prints the reduction that each family will use. `"group_mean"` does not reuse
results made from original rows: use a new `inversions_root` for them. See the
[RL contract](../docs/oce_study_contract.md#opt-in-rayleigh-lamb-a0-resolution-policy-and-group-means).

A failed or edited upstream section invalidates downstream workspace values.
Re-run dependent sections, not only the last fitting or export step.


## OCE source dependency

The shared engineering standard is available through the central checkout referenced
in [`AGENTS.md`](../AGENTS.md). Lamb's opt-in `integrations/oce` translation layer
uses the MATLAB `+oce` package from the OCE_Workflow checkout.
`oceRepositoryRoot` locates a maintained OCE_Workflow checkout whose
`oce.results.recoverSummaryObservations` and `oce.io.loadAcquisitionTable`
APIs recover and validate source metadata. The code checkout is a machine-local
dependency, while output/input paths are experiment-root-relative.
To set the checkout once per MATLAB user profile, run
`setpref('LambFundamentalSolver','oceRepositoryRoot',char(oceRoot))` in the
Command Window with `oceRoot` set to the absolute OCE_Workflow repository root
(not its `src` folder). Each human workflow reads this preference in section 1.
An explicit `oce_repository_root` assignment after section 1 takes precedence
for that run; programmatic callers still supply `config.oce_repository_root`.
No workflow searches for a checkout or infers a parent folder. Initialization
checks that MATLAB resolves both OCE recovery and metadata APIs from the chosen
checkout; a missing or competing checkout is an error. The used OCE commit is
recorded in inversion provenance when a result is saved.

## Default storage and relative overrides

Only `study.experimentRoot` and the OCE repository code location are
machine-specific input anchors. No general filesystem destinations are
hard-coded in any workflow. Unless overridden, the input summary is
`Results/<subexperiment>/summary.mat` relative to the experiment root. Single
and batch inversions share one output layout, next to `OCE_Experiments` under
the same user-chosen parent directory:

```text
<user-chosen-parent>/OCE_Experiments/<experiment>/Results/...
<user-chosen-parent>/OCE_Inversions/<experiment>/<subexperiment>/
    RayleighLamb/<case>/inversion.{mat,fig,tif}
    mRLFE/<case>/inversion.{mat,fig,tif}
    AEAlphaGamma/<case>/inversion.{mat,fig,tif}
    AcoustoelasticIOPHGO/<case>/inversion.{mat,fig,tif}
```

The case identifier is derived deterministically from the excitation mode,
Pulse period, reviewed condition ID and signed scan direction. **The bandwidth
is not part of this identifier**: a distinct fit/band for the same physical
case must use a new reviewed `study.outputTag` to avoid collisions. A caller or
agent can supply `study.outputRelativeFolder` to redirect output anywhere
**inside the active output root**. Both custom fields are optional and not
needed in the MATLAB Editor's user configuration section. For a nonstandard
summary location use `study.summaryRelativeFile`, always relative to the
experiment root; absolute summary/output
overrides and parent-directory traversal are rejected. Generated outputs are
never overwritten. Updating `study.subexperimentId` recomputes default paths
instead of keeping destinations from the preceding study.

Inversions never relocate or edit OCE `Results` inputs. Set `inversions_root`
(human Editor workflow), `plan.inversionsRoot` (programmatic batch) or
`study.inversionsRoot` (single study) to an **absolute** `OCE_Inversions`
destination if desired. All three name the external root above the experiment
folders; the default layout appends `<experiment>`, so do not include it.
The default root applies only when `experimentRoot` is directly inside
`OCE_Experiments`; it uses
`fullfile(fileparts(fileparts(experimentRoot)),"OCE_Inversions")`.
For any other directory layout, a batch requires an explicit absolute
`inversions_root` or `plan.inversionsRoot`; a single study without
`study.inversionsRoot` writes to
`<experiment>/Results/<subexperiment>/Inversions/<model>/<case>/`.
The parent directory can have any name. `outputRelativeFolder` overrides are
interpreted relative to the active output root.
All output tags, no-overwrite checks, optional FIG/TIF and failure records
still apply. No existing inversion outputs are migrated. AE-αγ cases saved
before the model was renamed stay in `Plate/<case>/`: when the same case has no
MAT in `AEAlphaGamma/`, that archived MAT is checked and reused in place, and new
figures go to `AEAlphaGamma/<case>/`. A new fit of an archived case needs its own
`study.outputTag`.

## Human experiment-wide inversion batch

Open [run_experiment_inversion.m](run_experiment_inversion.m)
in **MATLAB Editor** and run its sections in order. Set `experiment_root`,
review the preferred or explicitly assigned `oce_repository_root`, and set
`condition_keys` (the exact recorded mechanical metadata columns), the
selected models/directions/repetitions, and the
model-specific reviewed physical inputs in section 1. For uniaxial-stretch
acquisitions `condition_keys="strain_percent"` is an example, not a value
inferred from a folder name.

Use the shared `material` and `geometry` configuration with explicit SI fields:
`density_kgpm3` (kg/m^3), `geometry.thickness_m` (current full m, a
placeholder replaced by OCE for median/per-acquisition geometry policies), and
`poisson_ratio` (dimensionless, RL only). Set the independent
`rl_mu_initial_guess_Pa` and `rl_mu_bounds_Pa`, and provide the model-specific
model-assumption justifications. The public RL fitting boundary maps those
unit-qualified inputs to its retained native mathematical parameter symbols;
AE-αγ accepts the same density/thickness fields directly. Do not assign
placeholder values or infer physical parameters from paths.

mRLFE is opt-in in the batch: add `"mRLFE"` to `families` only after completing
`mrlfe_fit_config` (branchName `A0Like`/`S0Like`, canonical SI `fixedParams`,
`freeParams`, `initialGuess`, `bounds`) and `mrlfe_review`. These are copied
unchanged; the shared `material`/`geometry` fields do not fill mRLFE physics.
mRLFE accepts only a scalar geometry (`thickness_policy="oce_median_per_case"`
or `"explicit_constant"`; per-acquisition is rejected), and its strict
full-axis support rejects unsupported axes without repair (see the human
workflow description above). A completed mRLFE batch case carries the same
no-experimental-validity caveat as the manual workflow.

For an experiment-wide batch, `thickness_policy="oce_median_per_case"`
is the default. Each acquisition with a selected fitting row contributes its
directional OCE thickness **once**, regardless of how many original frequency
rows it contains. The median is applied to all selected frequencies and
repetitions in one case. This is a deliberate uniform-plate approximation, not
a measurement of spatial thickness uniformity. The measured source values
remain in the saved assembly. Changing the geometry policy requires a new
output case; no existing inversion MAT/FIG/TIF is overwritten.

For clarity, `excitationMode` means QH/Pulse, native RL `branchName` means
A0/S0, and `review.modelBranch` is derived rather than entered twice.
`fit_frequency_selection`/`fit_frequency_hz` affect the fitting mask;
`plot_target_frequency_hz` only requests Pulse figure samples.
`full_band_reviewed=true` acknowledges use of all eligible fitting Hz, not
acceptance of invalid ridge bins or experimental A0 purity. Fields named
`*_model_assumptions_justification` document experimental hypotheses,
not a substitute for native support/acceptance diagnostics. The stable case
folder ID includes a source-condition fingerprint to distinguish different
literal strings, exponent signs and full-precision numeric values.
`strain_percent` supplied as a double or numeric text is displayed with
at most two decimal places, omitting redundant trailing zeros (for example,
`Strain_34_43pct_<8-hex fingerprint>`, `Strain_20pct_<8-hex fingerprint>`).
Scientific-notation text is converted to a numeric value **only for the label**;
the fingerprint continues to use the
exact recorded value and type. This display rounding never changes condition selection
or the scientific input. Existing output directories are not renamed or
overwritten; differently named results are new output cases.

Section 2 calls `buildOceInversionPlans(config)`, which locates
`Results/<subexperiment>/summary.mat` files and uses
`oce.results.recoverSummaryObservations` to validate and discover existing
acquisitions. Recorded frequencies and repetitions are not treated as
mechanical conditions. Original Pulse periods are preserved verbatim. Current OCE integration
requires the recorded `rep_id` to convert to a finite positive integer
(`repetitionId`); alphabetic repetition labels are not supported by this
native metadata contract and are rejected rather than silently renumbered.
A missing selected repetition or signed direction is an error.

Section 3 previews the independent, reviewable `plan.cases` arrays returned
for the explicitly selected families. The experiment-wide human script
`run_experiment_inversion.m` defaults to RayleighLamb and AE-αγ; add `mRLFE`
and/or `AcoustoelasticIOPHGO` to `families` and supply their reviewed
configurations to include them. Programmatic AE IOP/HGO batches use the same
planner, as described in the AE section below. The generated condition ID is a
stable path label derived from
recorded mechanical keys and exact values (for example,
`Strain_0pct_<8-hex fingerprint>`); it does not depend on acquisition or Pulse-period
ordering. The eight-digit fragment is a condition fingerprint, not a Git commit. The exact recorded condition values remain unchanged in each case. `fit_frequency_selection="all"` requires the user to set
`full_band_reviewed=true`; the selection is never inferred or
optimized. The researcher must review each case, physics, and output paths
before enabling `run_batches=true` in section 4.

The script never implements fitting, OCE I/O schemas, mask selection,
renderers or a second batch engine. Outputs use the separate batch
inversion root and cannot overwrite previous inversions. Discovery reads
actual OCE sources, whereas the underlying `plan.execute=false` preview
checks only structural fields and output paths. The Editor Run Section
path is required for this human workflow.

## AE IOP/HGO human and batch workflow

`run_ae_iop_hgo_oce_inversion.m` is the section-oriented Editor script for the
acoustoelastic IOP/HGO family, using the same discovery, preparation, review,
fit, save and plot functions as RayleighLamb and AE-αγ. In batch use, pass
`family="AcoustoelasticIOPHGO"` to `buildOceInversionPlans` (via
`config.families`) and `runOceInversionBatch(plan,"AcoustoelasticIOPHGO")`;
plans remain `execute=false` until explicitly authorized.

- **atlasA0 only.** Only the official `atlasA0` curve is fitted; S0 or any other
  branch is rejected. Diagnostics (`plotAeIopHgoFitDiagnostics`) never replace
  that curve. `executionProfile` ("Fast" | "Balanced" | "Robust") changes
  computational cost only.
- **Explicit SI physical inputs.** `study.ae.fixedPhysical` requires
  `radius_m`, `thickness_m`, `iop_Pa`, `mu_Pa`, `k1_Pa`, `k2`,
  `density_kgpm3`, `fluidDensity_kgpm3` and `fluidBulkModulus_Pa`; free
  parameters (`iop_Pa`, `mu_Pa`, `k1_Pa`, `k2`) need explicit initial guesses and
  bounds. Nothing is inferred, defaulted or unit-converted; NaN/empty
  placeholders are rejected. Researcher sources and justifications are
  recorded in `study.review`.
- **Scalar thickness.** `thickness_m` is one reviewed scalar current full
  thickness; OCE directional/per-acquisition thickness is not used.
- **Fixed mask and rows.** Selected observations must lie at or above the native
  atlasA0 initialization anchor (not trimmed); explicitly excluded DC remains
  in the original rows but is not evaluated by the native solver. Repetitions
  and the reviewed mask are retained. Reuse requires exact source, mask,
  native problem and assembly identity.

## Programmable batch workflows

Add `workflows/inversion` to your MATLAB path explicitly for callable functions and initialize
Lamb and OCE as with the interactive drivers. The single programmable batch entry point is `runOceInversionBatch(plan,family)`,
where `family="RayleighLamb"`, `"mRLFE"`, `"AEAlphaGamma"` or
`"AcoustoelasticIOPHGO"`. This avoids maintaining
model-only forwarding wrappers; each case is still reviewed and executed
by its own native physical family.

To construct plans without MATLAB Editor, call
`plans = buildOceInversionPlans(config)` after Lamb `startup` and explicitly
adding `workflows/inversion` to the path. Supply the discovery, observation
and physical-review fields listed in the function help, using the current
workflow section 1 configuration; the constructor supplies no defaults.
Its configured `oce_repository_root` is checked and its `src` added to the path.
`plans{k}` corresponds to `config.families(k)` and always has `execute=false`.
It shares the human workflow's discovery and case construction, recovers each
selected summary once across all requested families, preserves recorded
condition types/values and Pulse period text, and does not fit or write results.

Review the returned cases and retain the explicitly approved selection before
calling `runOceInversionBatch(plans{k},config.families(k))` for destination
preview. Building a plan neither confirms scientific choices nor validates
physical placeholders; full-band approval and all execution-time integrity,
physical-review and non-overwrite checks remain enforced by existing owners.
Set execution/write flags only after explicit researcher authorization. The
constructor does not return a recovery snapshot or bypass execution-time reads.

Executing a batch reuses one active summary's original OCE recovery across
consecutive cases. SHA-256 checks cover the full indexed source set before each
reuse; a changed summary, PhaseSpeed or AcquisitionParams file raises
`lamb:study:InputsChanged`. Initial shared recovery also checks source bytes
after OCE returns. Selections, masks and physical review are recalculated per
case; the final persistence hash check is unchanged. A different summary or
OCE checkout replaces the entry, bounding retained source products to one
summary. Interleaving summaries causes new recovery rather than retaining all
of them. Discovery in Editor section 2 remains a separate read-only operation.

The optional handoff `[batch,recovery]=runOceInversionBatch(plan,family,recovery)`
can share that entry between independently reviewed RL and AE-αγ plans. Start
with `recovery=[]`, pass only an unchanged returned value, and release it after
execution. The Editor batch does this automatically. The handoff is transient
and is never included in `batch`, `studyRecord` or `inversion.mat`. Advanced
callers can use the corresponding optional input/output of
`prepareOceInversionObservations` or `executeOceInversionStudy`; ordinary single
study calls retain independent recovery and their existing output contracts.

Manual Editor section 4/5 produces a derived `review` variable. It must not
be copied back into `study.review`: that struct contains only editable review
sources and justifications. Re-running the physical review section is safe and
recomputes the effective model branch and thickness policy from the study inputs.

Both call the same `executeOceInversionStudy` as their scientific execution
owner; the Editor scripts use the same preparation, review, fit, save and plot
functions. These are callable MATLAB functions and do not invoke
`matlab.desktop.editor`. One `plan.cases` element represents **one
subexperiment / reviewed mechanical condition / period (Pulse) / signed
direction / model / frequency-selection choice**. Do not combine QH and Pulse
observations or different mechanical states without a separately reviewed
joint-fit contract.

A minimal calling pattern, after building each case from the model-specific
interactive section 1 (no absolute paths inside case definitions):

```matlab
plan = struct();
plan.experimentRoot = experimentRoot;       % Local experiment root supplied by caller
plan.oceRepositoryRoot = oceRepositoryRoot; % Local OCE checkout supplied by caller
% plan.inversionsRoot = "D:/OCE_Inversions"; % Optional absolute external root
plan.cases = [case1, case2];               % Explicit complete reviewed study structs
plan.execute = false;                     % Read-only plan; no MATLAB/OCE input reads
preview = runOceInversionBatch(plan,"RayleighLamb");
disp(preview.report);

% Only after reviewing selections and output destinations:
plan.execute = true;
plan.saveResult = true;
plan.exportFigure = true;
report = runOceInversionBatch(plan,"RayleighLamb");
disp(report.report);
```

For AE-αγ call `runOceInversionBatch(plan,"AEAlphaGamma")` and supply
reviewed density, thickness policy and model-support evidence. The human
experiment-wide batch defaults to `thickness_policy="oce_median_per_case"`:
one median current full thickness across unique acquisitions represented in
the valid fitting mask, per condition/axis/signed direction. It retains all
selected frequency/repetition velocities and their original thickness records.
AE-αγ and mRLFE use this single scalar geometry throughout their one joint
fit (mRLFE supports no per-acquisition alternative).
`"oce_directional_per_acquisition"` remains a supported option; programmatic
plans must state their own reviewed policy. `plan.execute=true`
explicitly permits fresh native fits; set `plan.reuseOnly=true` to require
previously saved exact results instead. In reuse-only execution an existing
`inversion.mat` is loaded only after exact native request matching and current
source-hash verification; it is never overwritten. Its archived researcher
scientific review must match the current one before returning its saved record
or exporting any new figure linked to it. Changes to physical assumptions
must use a new reviewed output tag (or an in-memory figure with
`saveResult=false` that does not cite the archived MAT). An existing FIG/TIF remains
protected even when the MAT is reusable: select `plan.exportFigure=false` to
reuse without exporting, or use a new reviewed output tag for new figures.
Historic MAT selection fields are normalized only in the returned in-memory
record; their on-disk bytes and original field names are preserved.

The default full MATLAB figure export
is hidden during batch execution; it saves FIG and TIF and closes the GUI.
The batch first fits and saves every case, then draws the figures with common
vertical limits. If MATLAB stops between both steps, `reuseOnly=true` draws the
figures. If drawing or export fails, the saved MAT stays valid but the case also
gets `inversion_failure.mat`, and the batch refuses that case while the record is
there. To retry, move the record to another folder and use `reuseOnly=true`, or
use a new reviewed output tag. Retry only the cases without figures. Their scale
then covers only those cases, so use a new reviewed output tag for all of them
when all figures must share one scale.
`plan.continueOnError=true` optionally collects failures rather than stopping
on the first exception; `continueOnError=false` (default) rethrows the original
exception. The
[study contract](../docs/oce_study_contract.md#programmable-one-case-and-batch-execution-reviewed-inputs-only)
owns the failure records and the `partial` status.

Each batch case **must** supply `fitFrequencySelection="interval"` with two Hz
bounds, or `"explicit"` with its reviewed original target requests. The
`"all"` mode is allowed only with
`case.fullBandReviewed=true`. These selections are *not* discovered,
optimized or repaired by the batch. Original estimator quality masks and
source-row identities are preserved. A new saved `studyRecord.selection`
also records `fullBandReviewed` when supplied; this acknowledges a human choice,
not automatic scientific validity. Pulse graphic frequency sampling remains
separate from fit eligibility. Fit acceptance is numerical and does not validate
A0 modal purity or eliminate need for bandwidth review. In a dry-run the
batch checks only its destination plan and mandatory selection fields; it does
not attest to OCE data completeness, thickness, solver convergence or valid
bands. Full native and OCE tests are required for scientific execution.

## Ownership

Human drivers coordinate; they do not implement mathematical solvers, OCE schema
I/O, masks, visualization renderers or a second inverse model. Shared source
selection and provenance belong to `prepareOceInversionObservations` and
`oceInversionProvenance` in this directory. OCE owns source validation and
recovery, Lamb fitting owns model-specific inverse physics, and
`visualization/` owns rendering and FIG/TIF export.

See the [OCE fitting and physical review contract](../docs/oce_study_contract.md).
The maintained regression gate covers native numerical equivalence and workflow
structure. Actual MATLAB Editor **Run Section** behavior must also be smoke-tested
interactively; headless synthetic fitting tests do not exercise the Editor.
