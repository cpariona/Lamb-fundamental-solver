# Reproducible OCE studies with native Lamb fitting families

OCE owns acquisition processing, persisted scientific products, summary identity,
source recovery and descriptive comparison. Lamb owns model physics, inverse
algorithms, model-specific validation and native results. A study coordinates
their maintained APIs; it does not decode OCE files, repair scientific observations,
select alternate branches, duplicate fitting or implement another dispatcher.

Summaries and comparison products identify and describe recorded conditions.
Inversion consumes recovered individual observations, never averaged comparison
values or paired scan-axis statistics. QH and Pulse are acquisition modes, not
inversion models. Their eligibility depends on the explicitly selected native
model, physical inputs and observation review.

## Shared preparation, explicit model choice

`prepareOceFitObservations` translates one already validated OCE acquisition and
one signed direction. The caller selects the estimator, existing raw/smoothed
curve and fixed fitting mask explicitly. Original Hz, speeds, row order,
exclusions, source quality masks, directional geometry, processing references and
metadata references remain visible. Unknown thickness stays unknown. Opposite
directions and different conditions are separate cases, not automatically averaged.

`prepareOceQhFitObservations` assembles reviewed k-f target rows within its stated
experiment/subexperiment/condition and signed direction. It preserves the actual
selected-bin Hz and separately records physical excitation and requested target
Hz. Its `assembly.experimental` is not intrinsically an AE-αγ request. Every
consumer must still satisfy its native family's requirements.
Both this assembler and `prepareOceInversionObservations` reject a pool whose
sources differ in angular reference (canonical OCE `acquisition.angular_mapping`
versus the historical storage frame), signed scan-axis identity, axis angle or
oriented full-circle angle (`lamb:oceIntegration:IncompatibleAngularDirection`;
the QH assembler may first raise `lamb:oceQh:MixedGeometry` for a differing signed
axis). A missing mapping is never read as canonical, and no angle is converted.
Matching storage-frame labels leave physical orientation unverified, because a
historical result does not record its storage pattern. A pool that mixes OCE
projected and anterior arc-length speeds, or different arc parameters, is also
rejected (`lamb:oceIntegration:IncompatibleSpatialCoordinate`).

Successful preparation proves neither a valid request for every model nor an
identifiable inverse problem. Keep OCE observations, order, masks and provenance
unchanged. Family-specific fitting may construct a separate positive-frequency
evaluation grid without changing the original observations or residual weights.

For mRLFE fitting, positive frequencies are solved on a unique ascending grid
and predictions are mapped back to every original row, including repeated Hz.
For AE IOP/HGO fitting, the positive-frequency native grid similarly excludes
explicitly masked-out DC. Both retain excluded rows with unavailable predictions
and reject invalid selected observations rather than repairing their masks.
The native forward solvers retain their own frequency-domain restrictions;
AE also enforces its selected-frequency initialization anchor. No observations
are averaged or implicitly removed from the fitting objective.

## Canonical public physical inputs

New human-facing inputs use SI unit-qualified physical names shared across
families: `density_kgpm3` (kg/m^3), `thickness_m` (current full m),
`poisson_ratio` (dimensionless), and `mu_Pa` where a dimensional shear
modulus is entered. The RL public fitting builder accepts these three fixed
physical fields and maps them to unchanged native solver symbols
(`rho`, `thickness`, `nu`) only at its request boundary. Existing native
solver and historical MAT fields retain their model-owned names and semantics;
legacy fixed-parameter names cannot be supplied alongside their canonical
counterparts. AE-αγ already uses `density_kgpm3` and `thickness_m`.
Directional current thickness measured by OCE is still handled per original
acquisition; the scalar field is only a reference under that reviewed policy.

## Model-specific contracts

| Family and maintained fitting API | Explicit physical/model inputs and numerical boundaries | Native evidence |
| --- | --- | --- |
| Rayleigh-Lamb: `lamb.fitting.rayleigh_lamb.rlFitDispersionData` | Elastic parameters, current thickness, density, supported near-incompressible Poisson ratio; explicit A0/S0 choice, fixed/free parameters, bounds and execution options. Selected observations require positive finite Hz/Cp. Excluded nonpositive/nonfinite frequencies remain in place with unavailable predictions; positive finite frequencies use the canonical RL solver. Direct model evaluation still requires a positive finite full axis. | Fixed-mask model coverage, optimizer result, residuals/metrics, sensitivity and local identifiability; selected A0/S0 output and unchanged official solver diagnostics. |
| mRLFE: `lamb.fitting.mrlfe.mrlfeFitDispersionData` | Material modulus/viscosity, density, current thickness, supported Poisson ratio and fluid density/sound speed. Explicit A0Like/S0Like, numerical preset and fit-grid policy. Fitting preserves original rows, repeated Hz and explicitly excluded DC, while the public forward solver receives only positive finite unique ascending Hz. A branch ends only where its root is lost, and no fallback replaces it. | Native public-solver route, requested/effective configuration, branch/termination and coverage evidence, optimizer result, sensitivity and identifiability. |
| AE-αγ: `lamb.fitting.acoustoelastic_alpha_gamma.aeAlphaGammaFitDispersion` | Reviewed A0 support, one condition and signed principal direction, density and current full thickness per original observation (optional `experimental.observationThickness_m`; scalar legacy `physical.thickness_m` retained). Original unweighted Li regression with one shared `alpha,gamma` across observations. At least **two** independent frequency groups plus its existing observation/group rank, conditioning, eta-squared span and tensile-support screens. Optional `independentFrequencyGroupId` belongs to this family only. | `accepted`, `reasons`, unconstrained candidate moduli/residuals and explicit observation/group diagnostics. A returned candidate is not necessarily accepted. |
| AE IOP/HGO: `lamb.fitting.acoustoelastic_iop_hgo.aeFitDispersionData` | Geometry/radius, current thickness, IOP, matrix/fibre material parameters, tissue/fluid densities and fluid bulk modulus, with explicit fixed/free parameters and bounds. Only official `atlasA0`. Fitting preserves explicitly excluded DC/nonpositive rows but sends only positive finite Hz to the native evaluator; selected frequencies must meet its initialization anchor. AE-αγ assumptions and grouping fields do not replace this model's contracts. | Official atlas output and validity policy, fixed-mask coverage, optimizer result, sensitivity/identifiability and native model diagnostics. Diagnostic/fallback curves are not substitute observations or official predictions. |

The native builders for RL, mRLFE and AE IOP/HGO currently accept requests with
one selected observation; that does not establish parameter identifiability or
model support. This study contract adds no universal frequency-count requirement
and no three-frequency threshold. AE-αγ's two-group minimum remains specific to
AE-αγ. Each free-parameter set must be reviewed using its native diagnostics.

The nonlinear APIs do not expose AE-αγ's `accepted`/`reasons` schema. Preserve
`optimizer`, `residualInfo.coverageAccepted`, `sensitivity`, `identifiability` and
native model evidence separately. Optimizer termination, finite predictions,
adequate sensitivity and experimental support are distinct findings. Do not
manufacture a shared scientific acceptance boolean or rank test in the study.

Native RL fitting requires explicit `validMask=false` for nonpositive/nonfinite
frequencies; an absent/empty mask does not infer their exclusion.
Observation-aligned prediction arrays retain the input
length/order. When excluded frequencies cannot be evaluated,
`modelEvaluation.evaluatedObservationMask` identifies the positive finite rows;
unevaluated predictions/residuals/wavenumbers are NaN and model validity is false.
Positive finite excluded rows may still have predictions. The official
`modelResult` and `diagnostics` retain the canonical solver's unique positive
grid, including its singleton auxiliary request when needed. Full-axis
`reliability` counts describe prediction availability, including unevaluated
exclusions; `residualInfo` separately reports complete coverage of the fixed
objective mask. An excluded DC row is neither a missing selected prediction
nor evidence of a failed root.

Select models from reviewed physical assumptions before interpreting fitted
parameters. Native residual definitions, units and weighting can differ: AE-αγ's
regression residuals in Pa are not directly comparable to speed or normalized
residuals from another family. This integration supplies no cross-model score or
automatic model-selection rule. The opt-in
[comparative RMSE](#comparative-rmse-on-the-same-group-means) evaluates both
forward solvers on identical means in m/s and does not select a model.

## Opt-in AE-αγ resolution policy and group means

For a reviewed AE-αγ A0 k-f study, set `study.fitFrequencySelection = "resolution_policy"`
and `study.curve = "raw"`. A smoothed curve raises `lamb:study:AlphaGammaPolicyCurve`.
The plan builder accepts `config.fit_frequency_selection = "resolution_policy"` with
`config.families` limited to `"AEAlphaGamma"` and `"RayleighLamb"`. This derives a mask without a reviewed band or an
explicit observation mask. To reproduce the proposal's primary mean-route fit and
its native acceptance, also set
`reduction = "group_mean"` on the study or builder configuration. Omitting
`reduction` selects `"native_rows"`. Group means can also be used with a manually
reviewed band. Use one reviewed case thickness, for example `oce_median_per_case`,
and a distinct output tag when retaining multiple analyses of the same case.
Manual `all`, `interval` and `explicit` selections retain their existing contracts.

1. **Observation selection.** Within one condition, excitation mode and signed
   direction, start with finite, positive, directly supported observations.
   Compare κ = observed Hz / raw Cp with the source's first-null guard
   `ridge.quality.guard_cycles_per_m(1)` in cycles/m. The resolution policy
   conservatively excludes κ ≤ guard. This choice does not establish physical
   impossibility. The lower bound is the first physical group with positive
   median excess κ − guard across directly supported rows. Each fitted Pulse bin
   requires contributions from at least two distinct acquisitions after both
   resolution cuts. A bin with a single contributing acquisition is excluded as
   `single_acquisition` across its direct rows. A bin with no contributors and
   only one directly supported acquisition also carries this reason. QH groups
   use recorded excitation frequencies. The original rows and
   their exclusion reasons remain in `observationReview`. Missing quality in
   any selected source raises `lamb:study:MissingOceQuality`.

   At directly supported rows, flag a deviation from the group median κ larger
   than the source guard, a crop-limited first-guard search, or first-guard
   availability outside OCE's `measured` and `unavailable_no_alternative`.
   Within the policy mask, the QH trigger compares log Cp to the median over
   the group and its immediate neighbors at three scaled MAD. The Pulse trigger
   compares each log Cp with its bin median at 3.5 times the assessment's
   locally pooled cross-acquisition scale. The per-row logical
   `robustTriggerEvaluated` records whether a usable scale was available and
   the comparison ran. Alerts leave the mask intact.

2. **Native fit.** The existing AE-αγ fit uses all selected original rows or
   one representative per group, according to `reduction`. Each representative
   keeps its single observed Hz and uses the arithmetic mean of selected Cp.
   A group containing different observed Hz cannot be reduced.
   `assembly.groupMap.sourceRows` indexes the original observation review.
   `nativeResult.experimental` holds the exact fitted request. Native acceptance
   and reasons apply to that request. New fits use the native solver defaults
   unless the caller supplies `fitOptions`. The primary contrast is θ = α − γ in Pa.
   The individual α and γ are mathematical fit results with limited individual
   biomechanical reliability.

3. **Statistical evaluation.** The resolution policy adds a sibling
   `statisticalReport`. Its θ and interval always refer to the group-mean
   estimator, including when the primary native fit uses original rows. QH
   propagates pooled within-group log-Cp variance through the mean-route
   gradient with Σ(n_g − 1) degrees of freedom. Pulse deletes each acquisition,
   recomputes the pooled estimator on the full-data bin identities and uses
   n − 1 degrees of freedom. A single remaining contributor can represent a
   bin during deletion. Losing its last contributor makes precision unavailable
   with reason `deletion_removes_group`. The
   two-sided 95% t interval describes technical repeatability. Systematic
   spectral, geometry and model errors lie outside it. Two groups can support
   a native fit while precision remains unavailable. A rejected deletion still
   contributes its unconstrained estimate when both moduli are positive and
   every rejection reason concerns the tensile sign. Other deletion failures
   make precision unavailable. `signLimited` identifies a positive-moduli
   mean-route candidate rejected solely on tensile-sign grounds whose finite
   95% half-width places zero inside or at an endpoint of its interval.

   The report includes the group count, η² window, standardized extrapolation
   distance `E_ext = (1 − mean(η²))/std_population(η²)`, and two sensitivities.
   `includeResolutionExcluded` estimates θ with the guard and its lower-domain
   cutoff disabled, using directly supported rows and requiring each Pulse bin
   to retain rows from at least two distinct acquisitions.
   `removeAlerted` removes alerted rows from the fitted selection. The report gives
   candidate estimates and acceptance for mean, median and original-row routes,
   plus their spread. These diagnostics have no accuracy threshold. The
   evaluation is `not_evaluable` when precision is unavailable, `alerts` for
   an alert on a fitted row or an inadmissible sensitivity refit, and `no_alerts`
   otherwise. `alertedRows` lists fitted rows with alerts. Per-row alerts on
   excluded rows remain visible in `observationReview`.

   The report addresses only the stress difference θ = α − γ. α and γ
   remain mathematical fit outputs, and the report gives no precision,
   sensitivity or evaluation for the stretch ratio or for absolute stretches.
   A stretch obtained with `aeAlphaGammaInterpretModuli`, including its explicit
   `"uniaxial"` interpretation, remains a conditional interpretation that
   these diagnostics do not support.

The optional MAT fields record the report, policy identifier `plate_v4` and
the first guard per source. The existing source manifest and Lamb revision
cover the workflow and native solver. Batch `directionSummary` identifies
the native reduction, `nativeTheta_Pa` and `aeAlphaGammaNumericalAccepted`. It reports
the group-mean route in `pooledTheta_Pa`, `pooledAccepted` and
`pooledInterval95_Pa`. `directionComparison`
reports right minus left and both intervals for matching cases. It assumes
no between-direction correlation and performs no hypothesis test.

The approved scope omits model-residual sensitivity, Pulse effective sample
size (`n_eff`) and design effect, leave-one-block-out influence, the model-free
speed ratio and QH monotonicity.

## Opt-in Rayleigh-Lamb A0 resolution policy and group means

Rayleigh-Lamb A0 with `estimator = "kf_ridge"` accepts the same two options:
`study.fitFrequencySelection = "resolution_policy"` with `study.curve = "raw"`, and
`study.reduction = "group_mean"`. S0, `phase_gradient`, mRLFE and AE IOP/HGO reject
them with `lamb:study:AlphaGammaPolicy` when they are set on a study. Each option works
without the other, and omitting both keeps the original-row fit. Observation selection is
the step 1 described above, run by the same code. RL and AE-αγ therefore get the same mask,
exclusion reasons and alerts from the same policy and inputs. Alerts never remove a row.

`config.reduction` in `buildOceInversionPlans` applies to both the RL and the AE-αγ cases.
It does not reach mRLFE or AE IOP/HGO cases, which keep their original rows. Section 3 of
`run_experiment_inversion.m` prints the reduction of each family before any fit.
RL ignored `config.reduction` in earlier versions. With `"group_mean"`, a reuse-only request
for an RL result made from original rows now raises `lamb:study:RequestMismatch`, and
per-acquisition thickness is rejected. With saving on, a failed batch case also leaves
`inversion_failure.mat` in its folder. The batch then refuses that case, even with the right
`reduction`, until the record is moved to another folder.

**Native fit.** With `group_mean`, the unchanged RL objective fits one arithmetic
mean Cp per group at its measured Hz. `assembly.experimental`, `observationReview`
and `assembly.groupMap` keep the original rows, mask and lineage, and
`nativeResult.problem.experimental` holds the fitted means. Groups have equal
weight whatever their repetition count. With balanced groups of identical Hz and
one thickness, both reductions have the same least-squares optimum for μ, up to the
optimizer tolerance. With missing repetitions the two estimates can differ.
`group_mean` needs one reviewed case thickness, and
`oce_directional_per_acquisition` raises `lamb:study:AlphaGammaGroupThickness`. The
resolution policy alone accepts any RL thickness policy.

**Interval of μ.** Each RL `group_mean` result has a `statisticalReport` with
`estimator = "group_mean"`, `mu_Pa`, `interval95_Pa` and `precision`. A `native_rows`
result has none, because this interval does not describe that estimator. The interval is
approximate, two-sided and based on Student t:

- QH uses the delta method. It pools the within-group variance of log Cp, with
  Σ(n_g − 1) degrees of freedom, and propagates it through the implicit derivative of
  the least-squares optimum with respect to each mean. It assumes independent
  observations across frequencies and one log variance for all groups. The interval is
  too narrow when a repetition shifts several frequencies together. It can also be too
  narrow when the variance differs between groups of different size.
- Pulse deletes one acquisition at a time, recomputes the means on the full-data bins
  and refits μ. It uses n − 1 degrees of freedom, where n counts acquisitions. Bins
  of one acquisition are never independent replicates.

The interval describes technical repeatability at the fixed case thickness, density and
Poisson ratio. It does not contain geometry, spectral or model errors. It is not
clipped at zero. `precision.status = "unavailable"` gives NaN limits and one `reason`:
`mu_is_not_the_only_free_parameter`, `inadmissible_optimum` (not converged, or at a bound within the optimizer tolerance),
`no_within_group_replication`, `deletion_removes_group`,
`inadmissible_acquisition_deletion` or `nonfinite_precision`.

### Comparative RMSE on the same group means

`compareOceGroupMeanFits(rl, alphaGamma)` takes one RL A0 and one AE-αγ `group_mean`
result of the same case, from a batch or from two loaded `inversion.mat` files. It
requires an identical `assembly`, identical means, and equal thickness and density;
otherwise it raises `lamb:study:ComparisonMismatch`. The function evaluates each model
with its own forward solver and fitted parameters at the measured group Hz. It does not read
the curve stored with the fit. The RMSE in m/s uses every mean with equal weight. An RL
prediction is valid when the optimum converged inside its bounds, and an AE-αγ prediction
when the forward solver supports the fitted parameters. AE-αγ native acceptance is a separate
finding, reported in `models.nativeAccepted`. If one model lacks a valid prediction, both
RMSE values are NaN and `reason` names the cause and the model. No RMSE is computed on a
subset.

RL fits these speeds directly with one parameter, while AE-αγ fits ρCp² in Pa with
two. A lower RMSE therefore does not establish a better physical model.
A model with as many parameters as means fits them exactly, and the figure says so.

`plotGroupMeanModelComparison` shows the means, the repetitions and the valid
predictions. QH draws every used observation and mean. Pulse draws the used observations in
`graphicSamplingMapping` of the RL input and the means that contain one of them, as the
single-case figures do. `sampledForDisplay` marks them in `groups` and `repetitions`. The
curves keep every group frequency, and fits, RMSE and intervals never use this sampling.
Without a mapping, Pulse draws only the curves. For this figure, Pulse `group_mean` studies
record the mapping even with `showFigure=false`, when display frequencies or OCE sampling
exist.

Section 5 of `run_experiment_inversion.m` runs both functions after `group_mean` fits of the
two families. The exported figure is `rl_ae_alpha_gamma_comparison.{fig,tif}` in the RL case
folder, and its `UserData` holds the comparison. Repeating the section keeps an existing
figure.

### Persistence and reuse

RL archives made with these options use the existing MAT variables. They add
`studyRecord.selection.reduction`, the policy fields `selectionPolicy` and
`guardBySource` when the policy is used, and `statisticalReport` for `group_mean`.
Reuse requires the same native request, original rows, mask, group map, reduction, policy
and guards, besides the source-file rule below. A MAT without these fields is a
`native_rows` result and is reused only by that request. The policy of the archive is checked
with saving on or off.

## Maintained human AE-αγ inversion workflow

The maintained AE-αγ human workflow is [run_ae_alpha_gamma_oce_inversion.m](../workflows/run_ae_alpha_gamma_oce_inversion.m).
It replaces the pilot preview/export coordinator. It contains no specimen names,
absolute study paths, FIG input dependency, frequency optimizer or model dispatcher.
Open the actual driver in MATLAB Editor. Section 1 reads the optional
`LambFundamentalSolver/oceRepositoryRoot` MATLAB preference; an explicit
`oce_repository_root` assignment overrides it. Review the chosen checkout and
the explicit `study` fields. Run section 2 to initialize both repositories;
it resolves the active Editor file to avoid MATLAB's temporary Run Section file.
Run section 3 to recover observations and inspect `sourceMetadata` and
`observationReview` before fitting. These retain source rows/bins, repetitions,
actual Hz, original flags and the fixed fitting mask. See the
[human workflow guide](../workflows/README.md) for the sequence and opt-in gates.
The ordinary Lamb `startup` intentionally excludes `workflows/`.

| Configuration | Meaning |
| --- | --- |
| `experimentRoot`, `summaryFile` | OCE root and persisted MAT containing `experiment`; OCE owns recovery. |
| `experimentId`, `subexperimentId`, `sampleId`, `conditionId`, `condition` | Explicit identities and scalar mechanical condition entries: literal text for stored text, exact doubles for stored doubles. No folder-name inference or cross-type coercion. |
| `excitationMode`, `period_us`, `repetitions`, `scanAxisIndex`, `direction`, `curve` | QH/Pulse, literal Pulse period, repetition labels, signed direction and an existing raw/smoothed curve. |
| `fitFrequencySelection`, `fitFrequency_Hz`, `fullBandReviewed` | `all` requires an explicit `fullBandReviewed=true` acknowledgement in both manual and batch workflows; `interval=[low high]` and `explicit` select reviewed observed/nominal Hz. This acknowledgement does not validate any source-quality row. No nearest-valid repair or interpolation. |
| `physical`, `review` | Native AE-αγ density and explicit A0/thickness/density/support review; default direction-matched OCE current full thickness per original row, optional reviewed scalar alternative. |
| `fitOptions` | Native options, forwarded unchanged. Empty options reuse a supplied result's effective settings; a new request otherwise uses native defaults. |
| `existingNativeResult`, `existingAssembly`, `reuseOnly` | Approved native objects. When `existingNativeResult` is empty and the resolved `resultFile` exists, that MAT supplies both objects, replacing any supplied `existingAssembly`. Default `reuseOnly=true` rejects changed requests before fitting. |
| `plotTargetFrequency_Hz` | Pulse graphic targets, independent of fitting selection; compatible OCE sampling is preferred. |
| `showFigure`, `displayLabel`, `displaySubtitle` | One diagnostic with the approved fixed typography and renderer. |
| `saveResult`, `exportFigure` | Opt-in persistence; defaults create no files. Existing destinations are never overwritten. |
| `resultFile`, `figureFolder`, `figureName` | Resolved outputs, not configuration: assigned values are replaced. The resolved output directory supplies both paths; the figure basename is fixed at `inversion`. |

OCE's maintained `loadExperimentalLog` imports workbook columns as text before saving `AcquisitionParams_*.mat`. Therefore a numeric XLSX `added_mass_g` may be persisted as text: configure `study.condition` with the **stored MATLAB type and exact value**, e.g. `struct('added_mass_g', "9.053886")` for a text column, not a guessed `double`. Historical MAT tables with numeric columns still require exact double selectors. Inspect `sourceMetadata` or the persisted `acquisition_table` when preparing a study; do not convert historical MAT files to reconcile selector types.

For `explicit`, `fitFrequency_Hz` contains researcher-requested nominal frequencies.
QH matches the registered physical excitation values and retains the existing
selected FFT bins. Pulse reuses compatible OCE requested/selected-frequency
correspondences; otherwise it selects the nearest bin on each complete original
axis before applying quality. Excluded bins are never replaced by nearby valid
ones. Requests outside an original Pulse axis are unmapped, not clamped to an end;
unrecorded QH physical frequencies likewise select nothing.
`frequencySelectionMapping` retains source/repetition, requested Hz, observed Hz,
original source-bin index, quality and mapping origin, including unmapped requests.
It is retained in the workspace and with newly saved study results. Multiple
requests selecting one bin never duplicate that fitting row.

Pulse fitting and graphic requests use one mapping pass on each original source
axis. OCE's saved selected Hz are resolved to that axis; its aligned-summary bin
indices are never used as original indices. `graphicSamplingMapping` records the
same correspondence fields for display requests. The two masks remain independent:
changing graphic targets cannot add or remove fitting observations. Both mapping
tables are retained with newly saved study results.

The default thickness policy for the **manual single-study** workflow is
`oce_directional_per_acquisition` for both QH and Pulse; experiment-wide batch
defaults to a reviewed median (`oce_median_per_case`). Under the per-acquisition
policy, the native AE-αγ SVD takes `experimental.observationThickness_m`
with one source-recorded **current full** directional thickness per original
observation. QH keeps the measured value for each acquisition/frequency;
Pulse shares an acquisition/direction thickness only between that acquisition's
own FFT bins. Each selected row uses
`q_i=pi*f_i*observationThickness_m(i)/Cp_i`; the regression retains one
`alpha,gamma` per reviewed condition and signed propagation direction.
`physical.thickness_m` remains a non-operative, source-derived scalar reference
when the per-observation field exists. It does not pool, select, round, interpolate,
or substitute measured thickness. Missing selected thickness is an error.
A reviewer can instead explicitly choose `explicit_constant_current_thickness`
with an independently justified scalar, or `oce_reference_acquisition` with
one indexed original acquisition as a scalar-geometry approximation. Only these
scalar policies use `physical.thickness_m` across all rows. The batch
median policy is also scalar, counting distinct selected acquisitions once each
regardless of their number of frequency observations. Original SVD,
validity mask, physical-frequency grouping and coverage/acceptance screens stay
unchanged. Per-observation geometry assumes the local uniform-plate A0 relation
is meaningful and shared acoustoelastic coefficients describe the fitted state;
it does **not** model spatial-gradient scattering or prove homogeneity.

QH uses `prepareOceQhFitObservations`; its existing AE-αγ coordinator retains
physical-frequency coverage preparation. Pulse calls `prepareOceFitObservations`
per acquisition and concatenates every original row, including exclusions.
Both reach the same unweighted `aeAlphaGammaFitDispersion`, one request per condition
and signed direction. Pulse periods/repetitions are never spectral group IDs.

Reuse requires identical observations/mask/IDs, physical inputs, effective options
and source-result files. QH additionally compares the saved physical and
requested-frequency assembly, without duplicating grouping logic. Legacy outcome
containers can be opened manually and their canonical `nativeResult`/`assembly`
supplied explicitly. No generic legacy MAT decoder is added.

**Source-file rule.** The source-result files are identical when their absolute
paths are equal, in the same order. If the experiment folder moved, they are also
identical when the `studyRecord` of the loaded `resultFile` has the same
`experimentId` and, for each file in order, the same path relative to
`experimentRoot` and the same SHA-256 as the current file. Anything else,
including a missing or incomplete record, is a different source. Objects supplied
through `existingNativeResult` have no record, so their absolute paths must be
equal. Results of the opt-in `resolution_policy` also compare their whole
`assembly`, which contains absolute paths, so they are not reused after a move.

mRLFE and AE IOP/HGO problems also carry `solverRevision`, which changes when the
solver gives different speeds for the same request. A result saved with another
revision, or without one, is never reused. It stays as it is: it is neither
recalculated nor migrated.

That reuse check establishes numerical request compatibility, not historical
provenance equality. At unchanged absolute source paths, a compatible archived
native result remains reusable even when it lacks input hashes. Matching
`processing_run_id` alone never authenticates the bytes used during its
historical OCE processing.

When `saveResult=true`, the existing result MAT additionally contains
`studyRecord`, with no duplicate observation arrays:

- `selection`: experiment/subexperiment identities, root-relative summary and
  output destinations, condition with original value types, modality/period,
  repetitions, direction, curve, frequency and graphic selection.
- `code.Lamb` and `code.OCE`: Git commits, relative porcelain
  modification/untracked status and availability **without local checkout roots**.
  Missing Git evidence is explicit; dirty code requires preserving patches.
- `matlabVersion`, `matlabRelease`, and `inputFiles` (experiment-root-relative
  `path`, bytes, SHA-256). Hashes are checked against unchanged absolute
  input locations **before** references are converted for persistence.
  Before fingerprinting indexed files, the workflow requires the configured
  OCE checkout to provide `oce.results.resolveSummarySourceReferences`.
  That producer API validates paths and joins the acquisition identities.
  Input hashes cover the loaded summary, indexed PhaseSpeed files and canonical
  AcquisitionParams tables used for recovery, including indexed sources outside
  the final fitting selection. Files are fingerprinted before recovery and checked
  again before persistence; changed inputs block saving.
   Preparation captures file fingerprints only; the final provenance capture
   also records code state. The hash checks and persisted fields are unchanged.
  Batch execution shares one caller-scoped recovery snapshot for consecutive
  cases using the same experiment, summary and OCE recovery function. All
  indexed source bytes are checked by SHA-256 before reuse, including sources
  outside the fitting selection, and before/after the initial shared recovery.
  Changed sources reject reuse. Switching summaries replaces the single entry;
  interleaved summaries are recovered again. The snapshot contains original OCE
  products, never case selections, masks, reviewed geometry or native results.
  Each case derives these independently. The existing final persistence check
  remains mandatory. Single studies need not request or retain shared recovery.
- `numericallyReused`, `provenanceScope` and
  `historicalProcessingContentVerified=false`: the hash evidence applies to the
  current study inputs, never retroactively to historical processing.

### Lossless MAT storage and historical readers

New `inversion.mat` files use compressed MAT v7 instead of the HDF5-based
v7.3 layout. A variable whose reported workspace size reaches the 2-GiB v7
boundary retains v7.3 storage. This is a storage-version choice, not a change
to the logical container: variable names, types, dimensions and values remain
unchanged. No schema decoder, migration or reconstruction step is required.
`fitOceInversionNative`, `persistOceInversionStudy` and `renderOceInversionStudy`
continue to use MATLAB `load`, which reads both versions. Maintained consumers
do not require HDF5 paths or partial `matfile` access. Existing MAT files are
never rewritten, including during strict reuse. A new MAT is first saved to a
unique staging file in the destination folder and published by a no-replace
move only after the save succeeds; a failed save removes the staging file and
leaves no `inversion.mat`, and a destination that appears meanwhile is refused
with `lamb:study:OutputExists`.

The persistence audit retains all variables: `studyRecord`, `nativeResult`,
`assembly`, `fitConfig` (RL) or `physical` (AE-αγ), `review`, `observationReview`,
`frequencySelectionMapping` and `graphicSamplingMapping`. In particular, full
QH curves and masks in `assembly.lineage.prepared` remain present, including
unused bins; Pulse retains its complete prepared curves and excluded rows.
Compression reduces storage overhead without dropping scientific evidence or
introducing a new dependency on `PhaseSpeed.mat`. Source SHA-256 verification
and its historical-processing limitations remain unchanged. Native requests,
diagnostics and figures can still be interpreted from the stored payload;
fresh OCE recovery and current source authentication still require the original
experiment inputs.

Temporary v7 copies preserved every variable of the 288 archived QH inversions,
whose original files were not modified;
[PR #177](https://github.com/cpariona/Lamb-fundamental-solver/pull/177) records
the measurements. The maintained persistence regression covers QH/Pulse and
RL/AE-αγ with new v7 and historical v7.3 reuse, including byte-for-byte
preservation of existing files and changed-observation rejection. Pulse coverage is synthetic; the 288 real archives are QH.

The existing `nativeResult.experimental`, `nativeResult.options`, `physical`,
`review`, `assembly`, `observationReview` and frequency-mapping tables retain the
effective native request, fixed mask, physical justification, acquisition lineage,
original bins and quality flags. Together with `studyRecord.selection` they permit
scientific configuration reconstruction; numeric replay can call AE-αγ directly
from the native result without reopening OCE files. The portable
`studyRecord` references are relative to `experimentRoot`; the original
native/OCE lineage is retained **unchanged**, including any absolute path
strings supplied by its producer. Those historical reference strings are
not required to reconstruct the native numerical result, but replay on a
different workstation must rebind the OCE checkout and source experiment root.
No raw BIN, ProcessingConfig or
ProcessingRun manifest is read or hashed by this study; their references are
producer provenance, not verified historical inputs. Physical review references
are caller attestations, not additional files implicitly read by the study.

Use OCE PR #146's exact-identity producer/recovery contract; the integration README
pins its revision and legacy ambiguity boundary. No local label normalizer or
summary migration belongs to Lamb.

Historical constant-thickness inversions retain their original
`explicit_constant_current_thickness` policy and physical reference.
Manual single-study workflows still default to `oce_directional_per_acquisition`.
The experiment-wide batch defaults to `oce_median_per_case`, using a single
source-derived current full thickness per reviewed condition, axis and direction.
Do not rewrite archived reviews, physical inputs or native results.

Pulse uses compatible OCE selected Hz or original bins nearest explicit graphic
targets before applying validity. Missing/excluded bins stay absent. Per-source
graphic masks are checked against the renderer's exact-Hz selection; incompatible
grids require review instead of silently selecting additional rows. All numerical
diagnostics and acceptance still describe the complete fixed fitting request.

Workspace outputs include `frequencySelectionMapping`, `assembly`, `observationReview`, `nativeResult`, `reusedResult`
and, when requested, `fig`/`figureEvidence`. This study is AE-αγ only. RL, mRLFE and
IOP/HGO retain their model-specific direct APIs and scientific requirements.

## Maintained human Rayleigh-Lamb inversion workflow

[run_rl_oce_inversion.m](../workflows/run_rl_oce_inversion.m) exposes
editable MATLAB Editor sections for native Rayleigh-Lamb A0/S0 fitting. Its
configuration section constructs `study`, and its Editor-safe initialization
section adds the opt-in workflow and the explicitly configured OCE `src` path.
Defaults request reuse only and write no files.

Both human drivers consume [prepareOceInversionObservations](../workflows/inversion/prepareOceInversionObservations.m)
for the same exact condition/repetition/signed-direction selection and nominal-to-
original-bin mapping. It calls canonical OCE recovery and the existing preparation
owners; it is not another loader, translator or experimental schema. The fixed
mask and complete observation order remain inspectable before fitting. QH k-f
requests use the recorded selected target bin, retaining full source preparations
in the assembly; Pulse retains every original bin, including excluded DC rows.
The RL study also accepts the already recorded QH `phase_gradient` estimator;
it does not compute one or substitute it for missing k-f results. Pulse requires
`kf_ridge`. AE-αγ keeps its existing k-f contract.

## Maintained human AE IOP/HGO inversion workflow

[run_ae_iop_hgo_oce_inversion.m](../workflows/run_ae_iop_hgo_oce_inversion.m) and the
`"AcoustoelasticIOPHGO"` family of `runOceInversionBatch` fit the official `atlasA0`
curve through `lamb.fitting.acoustoelastic_iop_hgo.aeFitDispersionData`, with the
same selection, review, reuse, persistence and visualization owners as RL and AE-αγ.
`study.ae` carries explicit canonical SI inputs, translated to the native symbols
only by [buildOceAeIopHgoFitConfig](../workflows/inversion/buildOceAeIopHgoFitConfig.m):

| Canonical name | Native | Unit |
| --- | --- | --- |
| `radius_m`, `thickness_m` | `R`, `thickness` | m (current full thickness) |
| `iop_Pa`, `mu_Pa`, `k1_Pa`, `fluidBulkModulus_Pa` | `IOP`, `mu`, `k1`, `fluidBulkModulus` | Pa |
| `k2` | `k2` | dimensionless |
| `density_kgpm3`, `fluidDensity_kgpm3` | `rho`, `rhoF` | kg/m^3 (tissue, fluid) |

Every quantity is supplied: free parameters (`iop_Pa`, `mu_Pa`, `k1_Pa`, `k2`) need an
initial guess and bounds, and all others appear in `fixedPhysical`. No native default
fills a missing value and legacy native names are rejected. `executionProfile`
(`Fast`/`Balanced`/`Robust`) changes cost only. Constraints specific to this family:

- Only `atlasA0`; S0 and diagnostic branches are rejected (`lamb:study:AEBranch`).
  The derived `review.modelBranch` is `A0`.
- One reviewed scalar current thickness. OCE directional/median/reference thickness
  policies are not applied; thickness is never fitted. Measured OCE thickness remains
  provenance only, like load, mass and DIC, which are not fitting constraints.
- `radius_m` is the `R` of the Laplace prestress `sigma = IOP*R/(2*h)`
  ([aeComputePrestressSigma](../src/+lamb/+models/+acoustoelastic_iop_hgo/+constitutive/aeComputePrestressSigma.m)).
  The model does not name the surface that `R` refers to; thin-shell membrane theory
  writes this relation for the middle surface. `review.radiusSource` states which
  surface the supplied radius describes (anterior, posterior or middle) and how it
  was obtained. For concentric surfaces of current full thickness `h`,
  `R_middle = R_anterior - h/2`; the anterior and middle radii change `sigma` by the
  factor `R_anterior/(R_anterior - h/2)`, about 2.3-3.7% for h = 0.55 mm and anterior
  radii of 7.8-12 mm. An OCE anterior radius, such as the optional
  `borders.curvature` diagnostic of `PhaseSpeed.mat`, is never substituted
  automatically, and its lateral scale needs the OCE lateral calibration E10 before
  quantitative use.
  The researcher selects, converts and justifies the value.
- The complete original frequency axis and fixed `validMask` are passed unchanged.
  Explicitly excluded nonpositive/nonfinite rows, including DC, remain in place
  and are not evaluated by the native solver. Selected invalid Hz are rejected
  by `aeBuildFitProblem` (`lamb:fitting:AEInvalidSelectedObservation`); selected rows
  below the native initialization anchor raise `lamb:fitting:AEObjectiveOutsideSupportedRange`.
  The workflow never trims or repairs observations.
  Review preflight builds the native problem and runs no forward solve.
- Native reuse requires an identical native request and mask, and identical source files
  under the source-file rule of the AE-αγ workflow section above. `fitConfig` in
  `inversion.mat` stores the researcher SI inputs (`researcher`) and the native request (`native`).
- Reports use the native phase-speed RMSE (m/s) over the fixed mask. It is a numerical
  residual, not a model-acceptance test or biomechanical validation.

### Rayleigh-Lamb selection fields

RL uses the common selection fields above plus:

| Configuration | Native RL meaning |
| --- | --- |
| `estimator`, `curve` | Explicit `kf_ridge` raw/smoothed, or recorded QH `phase_gradient` (curve unused). |
| `observationMask` | Empty uses the existing source-quality/frequency policy. A supplied logical vector is the exact original-row mask and must respect frequency selection. Invalid selected values are rejected, never repaired; original ridge flags remain separate evidence. |
| `fitConfig` | Native branch, fixed/free parameters, initial guesses, bounds, solver options and fitting options; no AE-αγ group policy or SVD fields. Units are native SI. Scalar `fixedParams.thickness_m` is used under `explicit_constant` or `oce_median_per_case`; per-observation OCE geometry instead uses `experimental.observationThickness_m`. |
| `thicknessPolicy` | Manual single default `oce_directional_per_acquisition`: one source-recorded current full directional thickness per observation. Batch default `oce_median_per_case`: one median across unique selected acquisitions, shared by every fitting row. `explicit_constant` retains an independently reviewed scalar. Missing selected acquisition thickness rejects the median request. |
| `review` | Derived `modelBranch`, `thicknessSource`, `thicknessJustification`, `densitySource`, `fitParameterJustification` and `modelAssumptionsJustification`. Explain measured fixed inputs and any fitted-parameter bounds/initial values, without inventing experimental validity. In the OCE thickness policy, source/justification are set to the actual recorded measurement policy. |

The current full thickness comes from the already selected OCE signed direction
(`borders.directional_mean_thickness_mm`, converted to meters). QH retains a
separate thickness for each selected acquisition/frequency; Pulse repeats each
acquisition's thickness only across that acquisition's original FFT bins. No
median or pooling is applied in this **per-acquisition** policy; the batch
`oce_median_per_case` option deliberately computes one scalar across selected
acquisitions, never averaging their frequency observations. The native
Rayleigh-Lamb evaluator solves separately on
each set of **exactly equal** thickness values, while retaining original
observation positions and one shared fitted modulus. It does not create a
single fictitious canonical model result for multiple geometries: native
model products and diagnostics are retained by thickness group. The scalar
`allParams.thickness` is a non-operative reference in this mode, never the
height used to evaluate all observations. Fitting a scalar thickness is
incompatible with this option. The RL figure presents the selected directional
thickness range and does not connect model curves for differing thicknesses.
`explicit_constant` preserves legacy single-height behavior when an
independently reviewed constant is needed. AE-αγ now supports
its own native per-observation geometry through `experimental.observationThickness_m`.
Unlike RL, it applies each h_i directly in the dimensionless A0 master curve
before one unweighted SVD of shared `alpha,gamma`; it does not independently
solve a new regression for each thickness group.

The native `rlBuildFitProblem` validates and resolves defaults without evaluating
the forward model. Reuse compares its effective value fields with the saved native
problem, including all observations, fixed mask, branch, parameters, bounds,
numerical/optimizer options and source-result order. QH additionally verifies
physical/requested target frequencies and original selected bins. If anything
differs, `reuseOnly=true` rejects before optimization. Native configuration or
source changes never silently trigger a fit. Setting `reuseOnly=false` explicitly
permits one call to `rlFitDispersionData`; repetitions are not averaged unless
`study.reduction="group_mean"` is set.

A saved `nativeResult` and `assembly` can be recovered when saving is off if
the resolved `resultFile` is the saved MAT and `existingNativeResult` is empty.
Alternatively supply `existingNativeResult` and `existingAssembly` explicitly.
Historical containers remain manually opened rather than decoded through a
generic legacy loader. A new save requires a different, absent destination.
The MAT retains `nativeResult`, `assembly`, `fitConfig`, `review`, the two mapping
tables, `observationReview` and `studyRecord`. The native `problem` owns resolved
options/parameters; selection records do not duplicate the observation arrays.
An explicit mask is reconstructible from `observationReview.validMask`, with its
policy recorded separately. The common [oceInversionProvenance](../workflows/inversion/oceInversionProvenance.m)
records the same current input hashes, code state and provenance limits as AE-αγ.
The full-summary hashing scope is intentionally unchanged.

Numerical reuse does not authenticate historical processing bytes. A corrected
metadata source must remain linked to its correction record; retain superseded
requests/caches as historical evidence instead of relabelling them in place.
Check active metadata before applying any old correction package.

Both studies render the retained native result and export only through
`saveInverseFigure`: editable FIG plus full-canvas 300-dpi TIF, with no overwrite.
They introduce no PNG export path. `openfig(...,'new','visible'); drawnow` reopens
the editable product; scientific replay consumes the saved native request/config,
not FIG or raster data. Pulse graphic bins remain independent of the fitting mask.
The AE-αγ/RL renderers retain their native diagnostic panels: B is AE-αγ's
Pa regression or RL's native parameter summary, and C uses each model's own
residual definition/units. RL's observation-thickness option displays its
measured thickness range and keeps predictions for different exact thickness
groups on separate model lines.
RL convergence/identifiability and AE-αγ native acceptance are not interchangeable
and establish neither experimental A0 purity nor physical model validation.

## Programmable one-case and batch execution (reviewed inputs only)

The source-of-truth for human and batch coordination is
`workflows/inversion/executeOceInversionStudy.m`, with shared physical review
(`reviewOceInversionPhysics`), exact-source native fitting and reuse
(`fitOceInversionNative`), provenance persistence and pure result rendering.
The manual Editor drivers retain their section boundaries, delegating to the
same owners. The maintained programmable entry point is
`runOceInversionBatch(plan,family)`, with `family="RayleighLamb"`, `"mRLFE"`,
`"AEAlphaGamma"` or `"AcoustoelasticIOPHGO"`, avoiding redundant forwarding wrappers.

`buildOceInversionPlans(config)` is the shared discovery and plan-construction
owner for the experiment-wide human workflow and programmatic callers. Its
explicit configuration uses the workflow section 1 fields (documented in its
help), with no copied defaults or inferred physical decisions. It returns
one plan per selected family in configuration order, always `execute=false`.
It recovers each selected saved summary once through OCE and preserves exact
recorded condition values/types, repetition identities and Pulse period text.
It performs no fitting, persistence or output preflight; use the existing
`runOceInversionBatch` for preview and separately authorized execution.
Discovery does not substitute for execution-time integrity or physical review.

Each independently reviewed case keeps the same recorded condition, signed
direction and frequency selection it would have in a human Run Section.
No automatic bandwidth optimization, robust outlier rejection, parameter
retuning, source-quality repair, modal identification or QH+Pulse pooling is
implemented. The batch refuses an unreviewed frequency-selection field and
requires a specific `fullBandReviewed=true` acknowledgement for `all`.
The same acknowledgement is required by manual MATLAB Editor workflows at
the shared observation-preparation boundary.
A read-only batch plan is the default; enabling `plan.execute=true` authorizes
native fitting. Output MAT, FIG and TIF are independently controlled. With
`plan.reuseOnly=true`, an existing exact-match `inversion.mat` is reused
read-only and is not rewritten; its recorded input-file hashes must match the
current sources. Reused MAT and newly exported figures must also retain the
same researcher-supplied scientific `review` (after read-only legacy name
normalization). Changed scientific hypotheses require a separately reviewed
output tag, or presentation explicitly disconnected from the saved MAT
(`saveResult=false`). Numerical equality alone does not authorize changing
archived scientific claims. Figure destinations remain non-overwritable. Any
historic `studyRecord.selection` naming is normalized in the returned record only.
Legacy visualization `modelSupportReference` and prior review-source labels
are accepted at a read-only provenance boundary, not rewritten into older MATs.
The derived `review` must remain separate from editable `study.review` so
manual MATLAB Editor review sections can be repeated without inconsistent state.

The [workflow guide](../workflows/README.md#default-storage-and-relative-overrides)
owns the default output root, the output layout and the overrides.
`studyRecord.selection.outputBase="inversionsRoot"` explicitly
identifies how to interpret `selection.outputRelativeFolder` without saving
machine-specific paths. A selection without `outputBase` refers to
`experimentRoot`. The resulting `studyRecord` retains fixed observation masks, original row mappings and
input hashes relative to `experimentRoot`; the original native OCE payload
and mechanical review remain alongside it.
Batch failures with `saveResult=true` create a separate
`inversion_failure.mat` in the case output folder, retaining the reviewed
request, error identifier, portable stack-location names and UTC time; an earlier failure file is never
replaced. `saveResult=false` leaves the failure in the returned batch report
only. A failure before fitting is **not** a fitted result or physical finding.
If native fitting succeeds but persistence or presentation fails, the batch
reports `partial` and retains the native result in the returned `results` and
its metrics in the returned `report`. Its failure record distinguishes the
completed stage (`completedThrough`) and references any saved native MAT by a path relative to the batch `inversionsRoot`, with
a `nativeResultBase` marker. A one-output call to
`executeOceInversionStudy` still raises downstream errors; its optional second
output returns that error alongside the completed fit for batch coordination.

**Batch geometry policy:** `thickness_policy="oce_median_per_case"` takes one
recorded full directional OCE thickness from each distinct acquisition with
at least one selected fitting observation. The median across those acquisitions
is the sole current full thickness for every retained frequency and repetition
within that case, in both RL and AE-αγ. Original thicknesses, identities and
masks remain in `assembly`; the derived scalar and policy are retained in the
native request and review. Technical repeats are not interpreted as independent
mechanical states. RL still fits one material `mu`, AE-αγ one shared
`alpha,gamma`; the native AE-αγ QH physical-frequency coverage check is unchanged.
The legacy `oce_directional_per_acquisition` policy remains available for both
models and produces thickness-specific model predictions. Other scalar policies
remain available for separately reviewed geometries.

## Manual MATLAB sections

Keep preparation, physical review, model choice and fitting separately executable.
The following are coordination examples; the caller supplies all reviewed
selections and configurations before running a fitting section.

```matlab
%% 1. Initialize the reviewed OCE and Lamb revisions
% Run each repository's documented startup/path setup explicitly.
% Record commits and the hash of any uncommitted validated patch.

%% 2. Recover and select original observations
saved = load(summaryPath, 'experiment');
sources = oce.results.recoverSummaryObservations(experimentRoot, saved.experiment);
% sourceRow identifies one reviewed record in this recovered summary.
prepared = prepareOceFitObservations( ...
    sources(sourceRow).scientific_result, selection, observationMetadata);
experimental = prepared.experimental;
% Alternatively use prepareOceQhFitObservations(sources, qhSelection), then
% experimental = assembly.experimental; retain the complete assembly lineage.

%% 3. Review physical support and construct the native configuration
% Supply current physical measurements, model/modal support evidence,
% fixed/free parameters, bounds, weighting and numerical options explicitly.
% Execute only the fitting section for the selected, reviewed family.

%% 4a. Rayleigh-Lamb
nativeResult = lamb.fitting.rayleigh_lamb.rlFitDispersionData(experimental, rlConfig);

%% 4b. Modified Rayleigh-Lamb
nativeResult = lamb.fitting.mrlfe.mrlfeFitDispersionData(experimental, mrlfeConfig);

%% 4c. AE-αγ
nativeResult = lamb.fitting.acoustoelastic_alpha_gamma.aeAlphaGammaFitDispersion( ...
    experimental, alphaGammaPhysical, alphaGammaOptions);
% For the reviewed QH constant-current-thickness workflow, use the existing
% fitOceQhAlphaGamma(assembly, alphaGammaPhysical, physicalReview, alphaGammaOptions).
% That coordinator alone derives physical QH codes for the AE-αγ extension.

%% 4d. Acoustoelastic IOP/HGO
nativeResult = lamb.fitting.acoustoelastic_iop_hgo.aeFitDispersionData(experimental, aeConfig);

%% 5. Inspect and retain the unchanged native result
% Save nativeResult together with its exact request and source/review references.
% Evaluate external scientific validation separately; do not refit to load/DIC.
```

No family API is automatically invoked by preparation. Measured directional OCT
thickness is an observation, not a universal assignment to every family's physical
configuration. A separately justified current thickness is permitted where the
native contract supports it. Load, applied mass and independent DIC strain are
not implicit priors, fitting constraints, weights or model-selection evidence.

## Minimum reproducible study record

For each separately reviewed condition, signed direction and model choice, keep:

1. `study.m`: manually executable sections identifying the selected family and
   canonical API, estimator/modal assumptions and the order of reviewed operations.
2. `request.mat`: the exact prepared request or QH assembly, unchanged mask and
   row mapping, native physical/configuration structs, units and fixed/free
   parameter decisions. Include repository commits and validated patch hashes;
   reference the OCE summary/source products and their available content digests.
   Retain original run/processing references and recovery provenance, including
   unavailable or historical evidence. Do not create a second canonical metadata table.
3. `native_result.mat`: the complete returned native fitting result, including
   rejected candidates and diagnostics, or the native exception if request
   validation fails. Retain the original request when no fit can run.
4. **review.md**: reasons for observation eligibility, physical/model support,
   numerical and identifiability assessment, uncertainties/limitations and any
   independent experimental validation. Reference measurements instead of
   changing inputs to obtain an accepted result.

An OCE scan-axis comparison table is a descriptive summary; it is not a substitute
for original signed-direction observations. Requested sample Hz, physical QH
excitation, actual selected-bin Hz and original/aligned bin axes must stay distinct.
Pulse periods describe acquisition conditions, not independent spectral groups.

## Experimental pilots and combined observations

Keep pilot configuration and results in a configurable external analysis root.
Retain relative source references with an explicitly supplied experiment root,
repository revisions and uncommitted patch hashes, original source hashes,
reviewed masks, full requests/results and output hashes. Relocation changes root
configuration, not datasets, saved observations or scientific APIs. Preserve
earlier reports as historical evidence; do not silently overwrite them.

The maintained manual driver is `workflows/run_ae_alpha_gamma_oce_inversion.m`.
`integrations/oce/` owns the existing translation/preparation and QH coordinator
APIs, not the study script. Dataset-specific selections, physical review and
outputs remain external. The study coordinates canonical APIs in separately
executable MATLAB sections.

An exploratory fit may explicitly declare A0 and remaining model support as
working hypotheses. Record that evidence class separately from reviewed physical
inputs and the native accepted/rejected status; numerical acceptance cannot
confirm the modal or material assumptions. A representative scalar current OCT
thickness requires an explicit condition/direction selection policy and all
original measurements with their descriptive variability. A median or range is
not a calibrated uncertainty estimate, and no scalar is silently reused across
states or directions.

QH-Pulse condition matching is an explicit reviewed assertion, not a consequence
of equal specimen names, folder labels, strain text or scan-axis numbers. Record
the physical state correspondence and signed propagation geometry. Missing strain
remains missing; a support document can be referenced without rewriting metadata.

A joint QH+Pulse inversion additionally requires documented compatibility of the
current material state, physical/modal support, thickness/density reference,
calibration, geometry and observation eligibility. Review dependence/correlation,
relative acquisition multiplicity and the selected model's residual definition.
Do not automatically concatenate observations, assign equal dataset influence,
discard correlated bins or turn Pulse periods into frequency groups. AE-αγ's
optional physical QH groups qualify its existing coverage screen; they do not
define a joint-dataset weighting or independence policy. A combined request that
lacks these decisions remains explicitly blocked, rather than introducing a new
solver or implying experimental validation from a native accepted result.

When AE-αγ receives no optional explicit group IDs, its legacy diagnostics group
exact observed Hz. For a Pulse curve this does not establish independent physical
excitations or statistical independence of spectral bins. Preserve that native
meaning instead of borrowing the physical QH grouping interpretation.

## Inverse presentation after native fitting

Use the [visualization contract](../visualization/README.md) to present
stored AE-αγ results and their reviewed request/provenance. Do not rerun fitting
to generate figures. Supply original ridge evidence and repetition identities
where available, retain excluded/nonfinite rows, and distinguish the fixed native
mask from robust/shared display limits. Save complete inspection views when
shared limits clip original observations or predictions. Figure data retains
the source references and clipping counts, including maxima outside the scale.

Parameter trends require explicit caller-reviewed mechanical coordinates and
signed axes. Pooled repetitions, raw/smoothed variants and per-repetition analyses
are not independent experiments. Keep modal/model-support limitations visible and
retain rejected native results. A later metadata correction must reference its
separate correction record; a plot must not rewrite a historical request/result
or silently invent the missing original metadata. Figures and FIG/TIF exports
are derived presentation, not new canonical scientific products. Other native
families keep their own equations, data requirements and residual definitions.

## Validation boundary

The maintained OCE-preparation suite tests lossless translation and direct/native
equivalence for all four families. Contract cases preserve excluded DC and duplicate axis entries and verify
family-specific fitting behavior without changing original masks or observations.
The native AE-αγ/QH suites own its two-group coverage extension. Each repository's
maintained gate owns regression evidence; no reference update is part of integration.

Synthetic tests establish API/contract behavior. They do not certify hardware,
experimental provenance after same-ID edits, statistical independence, model
selection, modal purity, material assumptions or experimental fit validity.
