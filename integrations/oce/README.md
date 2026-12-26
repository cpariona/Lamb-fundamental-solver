# OCE observation preparation

For manual model selection, native request requirements, distinct result semantics
and the minimum reproducible study record, see the
[OCE study contract](../../docs/oce_study_contract.md). Preparation does not select
Plate or impose Plate's independent-frequency-group requirements on other families.

`prepareOceFitObservations(oceResult, selection, metadata)` translates an already
validated OCE result into model-independent fitting observations. Normal Lamb
`startup` exposes this maintained integration API without initializing a GUI. OCE is an
optional external producer, not a dependency of Lamb's physics or inverse packages.
OCE's official loader/validator must run at the input boundary. No MAT/BIN decoder,
schema migration, OCE processing or family dispatch is implemented here.

## Contract

`selection.directionIndex` uses acquisition order (`left_1,right_1,...`).
`selection.estimator` is explicitly `"kf_ridge"` or `"phase_gradient"`.
For k-f, `selection.curve` is explicitly `"raw"` or `"smoothed"`:

| Output | Source |
| --- | --- |
| `experimental.frequency_Hz` | Original k-f Hz axis, or phase-gradient physical target Hz |
| `experimental.Cp_mps` | Selected existing raw/smoothed k-f curve, or scalar phase-gradient speed |
| `experimental.validMask` | Explicit logical `selection.validMask`, represented as a column |
| `experimental.conditionId` | Explicit metadata, never derived from filename |
| `experimental.directionId` | Scan-axis index plus literal signed `left`/`right` identity |
| `experimental.integrationMetadata` | Unchanged caller metadata, including loading and repetition |
| `experimental.source` | Estimator/curve, original masks/status, acquisition/direction/angle identity, `angularReference` (`canonical` when `acquisition.angular_mapping` is present, otherwise `storage_frame`), processing-run reference, target and passband. `spatialCoordinate` is present only when OCE measured the speeds along the anterior arc length (`dispersion.spatial_coordinate`); its absence means the projected lateral axis |
| `measuredThickness_m` | Selected current full directional thickness in mm multiplied by `1e-3` |

Metadata requires `conditionId`, positive integer `repetitionId`, nonempty scalar
`loadingCondition` struct, `sourceResultFile` and `metadataReference`. Extra evidence
fields are preserved. Density and mode identification are deliberately not requirements
of observation preparation; they belong to a subsequently selected model/request.
References are retained, not authenticated against external logs by this translator.

For k-f, all three original `ridge` masks are retained, including their original
shape. Original ridge support, interpolation/extrapolation flags and the reviewed
fitting mask are distinct evidence. No source mask or filter passband is promoted
automatically into a fitting mask. The function does not fill gaps; already computed
OCE values are transferred exactly. Review of any filled/smoothed value's suitability
belongs to the explicit observation selection, not to an inferred modal policy.
For phase-gradient, the original status and its `status=="valid"` support flag are
retained. Disabled estimators raise an error; invalid scalar estimates remain NaN
when explicitly excluded. Estimators are never mixed or substituted for one another.

Every source frequency/Cp entry, including excluded values and DC, remains present.
Preparation rejects selected nonfinite/nonpositive Hz or Cp before canonical fitting
normalization can intersect the mask with finiteness. Preparation itself does not
call that normalizer: it returns the explicit mask and numeric column vectors
without counts or empty uncertainty fields. Nonlinear fitting normalizes its own
request; the direct plate fit needs no such additions. Tests verify exact masks
through downstream normalization and completed fits. No rows are removed, sorted,
collapsed, averaged or reweighted.
The GUI import APIs are intentionally bypassed: `guiPrepareExperimentalFitData`
removes invalid rows, sorts and uses duplicate means by default. Their GUI behavior
is unchanged and does not define this integration boundary.

The acquisition/angular permutation is followed explicitly. Left/right stays signed
relative to the OCE scan axis; Cp remains a positive magnitude. Material/laboratory
axis assignment requires reviewed geometry. Each acquisition, repetition, loading
condition and direction is prepared separately, with no automatic grouping or pooling.
Unknown measured thickness stays NaN, even if velocities are valid.

## Downstream ownership and current limitations

Consumers call the selected canonical `lamb.fitting` family API directly; see the
[demonstration](../../examples/oce_integration/README.md). Model parameters, bounds,
modal choice, physics/support validation, inverse equations, optimizer and diagnostics
remain with their established owners. Integration selects none of them. Preserve the
prepared request alongside the native fit result, since some fitting results expose
only a subset of input provenance.

Preparation is model independent; successful preparation does not imply support by
every family. Native Rayleigh-Lamb fitting preserves excluded DC/nonfinite rows,
evaluates only positive finite frequencies and reconstructs predictions in the
original order, with unavailable predictions explicit. Invalid selected data are
rejected without repairing the fitting mask. Its direct model evaluator still
requires positive finite frequencies. The study contract states how mRLFE
[fitting maps the original rows](../../docs/oce_study_contract.md#shared-preparation-explicit-model-choice)
and which axis its [public forward solver requires](../../docs/oce_study_contract.md#model-specific-contracts).
AE IOP/HGO keeps its atlas
support restrictions. The direct plate fit supports A0 only and requires explicit
current thickness/density and its physical assumptions. Errors/rejections must stay
visible. This change does not trim/regrid arrays or modify inverse algorithms to
make an unsupported request fit. No universal cross-family support is claimed.

Preparation requires validated per-acquisition OCE products,
reviewed estimator/mask selection, condition/repetition matching and signed geometry.
Experimental fitting additionally needs density, calibrated current physical thickness
and explicit model/modal support evidence. Pulse processing belongs to OCE.
QH target grouping follows the explicit policy below. Pulse full-dispersion
selection remains a separate workflow and can reuse `prepareOceFitObservations`;
a Pulse period or filter center cannot replace the measured dispersion axis.

Authoritative producer contract:
[OCE schema v4](https://github.com/cpariona/OCE_Workflow/blob/5d7f758cc95ff644a5817edbf5bf5daaf01e8d2d/docs/scientific_result_schema.md).

## Reviewed QH target assembly and Plate coordination

Plate studies require the exact-identity producer/recovery contract in
[OCE PR #146](https://github.com/cpariona/OCE_Workflow/pull/146), commit
`b2ea22b00423d3be08b03cd81db94fd397f2c581`, or a revision retaining that contract.
Text design labels remain literal; stored doubles retain their exact identities.
New summaries use `exact_table_values_v1`; legacy recovery is allowed only when
the indexed identity is unambiguous. Lamb does not reimplement that policy or
recover identities already lost by a producer. Matching processing-run IDs do
not prove historical content equality.

Use `oce.results.recoverSummaryObservations`;
Lamb neither vendors that implementation nor decodes its persisted products.
Initialize OCE separately, load an existing summary with MATLAB `load`, then:

```matlab
recovered = oce.results.recoverSummaryObservations(experimentRoot, saved.experiment);
assembly = prepareOceQhFitObservations(recovered, selection);
% Only after physical review; do not run this line for unqualified experiments.
outcome = fitOceQhPrestressedPlate(assembly, physical, review, options);
```

`selection` supplies explicit `experimentId`, `subexperimentId`, `conditionId`, a nonempty `condition` struct
of canonical metadata key/value pairs, `scanAxisIndex`, signed `direction`,
`curve`, `metadataReference`, and an `observations` table. Its columns are:

| Column | Meaning |
| --- | --- |
| `sourceRow` | Local row of the supplied recovered summary, one per reviewed acquisition |
| `binIndex` | Explicitly reviewed existing k-f target bin for that acquisition |
| logical `include` | Fixed fitting selection; excluded target rows stay present |

The initial maintained workflow supports k-f targets only. It does not pool
arbitrary QH FFT bins or mix estimators. The selected raw/smoothed value and
its actual selected-bin Hz are passed unchanged. Physical excitation Hz and
requested target Hz remain separate vectors. Full prepared curves, original
quality masks, current metadata, repetition/run/direction identity and producer
provenance remain in `assembly.lineage`. All reviewed rows must match the
explicit condition and the intended experiment/subexperiment/signed physical axis. The supplied row
order is preserved; no absent repetitions are synthesized. The caller is
responsible for specifying the physical coordinates that define the condition,
including condition keys not present in a subexperiment's frequency-only design.
Before rows are combined, both the QH assembler and `prepareOceInversionObservations`
call `assertOceDirectionCompatibility`, which requires every pooled direction to match
exactly on angular reference, scan-axis index, signed side, unsigned axis angle and
oriented full-circle angle (`lamb:oceIntegration:IncompatibleAngularDirection`, after
the assembler's existing `lamb:oceQh:MixedGeometry` check). Historical storage-frame results
are never treated as canonical or converted; homogeneous historical and homogeneous canonical
pools are unchanged. Matching storage-frame labels leave physical orientation unverified,
because a historical result does not record its storage pattern.
The same function rejects a pool that mixes projected and arc-length speeds, or arc-length
speeds with different parameters (`lamb:oceIntegration:IncompatibleSpatialCoordinate`).
Arc-length speeds already include the surface geometry: do not multiply them by the OCE
inclination or curvature factors.
Condition selectors must have the stored type: double values compare exactly
without display-text conversion; text values compare literally (`001` differs
from `1`). Numeric-looking text is not coerced into a numeric condition.

Metadata and original result identities must agree on experiment, subexperiment
and run. Specimen `sample_id` remains optional under the OCE contract: when
recorded, selected values must agree; when all are absent/blank, the group
reports `identity.sampleIdAvailable=false` without fabricating an identifier.
Mixing recorded and unavailable specimen IDs is ambiguous and rejected.
Optional `selection.sampleId` asserts an intended recorded specimen. Source
metadata are preserved unchanged. Cross-subexperiment equivalence is not
implemented; the current operation stays within one explicit subexperiment.

`sourceRow` is not a global acquisition identifier and must not be renumbered to
merge summaries implicitly. Local-row ambiguity and repeated source result paths
are rejected. Full `lineage.resultFile`, original acquisition identity, repetition
and processing provenance retain source identity even when run IDs repeat.

### Current scientific boundaries

Plate defaults to exact observed-Hz frequency groups. The QH coordinator compares
that partition with exact physical excitation-frequency values on the included
rows. If they agree, the historical native call and output are preserved. If they
differ, it supplies `experimental.independentFrequencyGroupId` to the same native
Plate API: positive integer codes derived from the exact physical values, without
rounding or frequency tolerances. Numeric AcquisitionParams frequencies are
preserved directly, without conversion through display text. Legacy numeric text
is parsed as physical Hz; already-lost identities cannot be reconstructed.

The original assembly remains unchanged. Only the native request copy receives
the codes, with all original observed Hz, speeds, rows, masks and contributions to
the unweighted regression retained. Native Plate owns the existing group-mean
eta-squared coverage, rank, conditioning and acceptance diagnostics; integration
implements no SVD or alternative acceptance rule. Native diagnostics distinguish
the observed-Hz index from physical coverage-group assignments; see the
[Plate diagnostic contract](../../docs/models/acoustoelastic_prestressed_plate.md#linear-inverse-api).

`nativeGroupingCompatible` still reports compatibility with the legacy exact-Hz
partition; false no longer blocks the fit. `nativeResult` retains the native fit,
and status is `accepted` or `rejected` according to native acceptance. One physical
frequency remains insufficient even when technical repetitions select different
FFT bins. Group identity does not establish statistical independence, validity of
the selected bins as A0 observations, mechanical equivalence or model support.
Physical excitation and requested filter-target Hz remain separate; only the
former defines QH coverage. No groups are derived from repetition/run IDs, bin
proximity or Pulse `period_us`. The QH preparer still rejects Pulse acquisitions;
Pulse broadband preparation remains separate and gains no period-based grouping.

Plate now accepts reviewed current full thickness for **each original
observation**, through `experimental.observationThickness_m`. For the
`oce_directional_per_acquisition` policy, the workflow copies the recorded
signed-direction measurement to each corresponding source row: QH retains each
acquisition's thickness; Pulse repeats its acquisition thickness only over its
own FFT bins. The QH coordinator verifies exact alignment with
`assembly.measuredThickness_m` and rejects missing/mismatched source evidence.
It never averages or fabricates thickness, and these values enter the native
`q_i=pi*f_i*h_i/Cp_i` directly before a **single** shared unweighted SVD.

The required scalar `physical.thickness_m` remains a non-operative reference
under the per-observation policy. The experiment-wide batch instead defaults
to `oce_median_per_case`: the workflow supplies the median thickness across
unique selected acquisitions as the scalar `physical.thickness_m`, while
preserving original thickness measurements and frequency/repetition rows
in the assembly. The QH coordinator accepts this reviewed scalar policy
without changing its physical-frequency coverage grouping or the native SVD.
Legacy `explicit_constant_current_thickness` and the reviewed
`oce_reference_acquisition` workflow policy also retain scalar geometry.
The QH coordinator accepts the effective native constant review for a selected
reference acquisition; it does not introduce a third scientific equation.
All Plate reviews require `review.modelBranch="A0"` and nonempty
`thicknessSource`, `thicknessJustification`, `densitySource` and
`modelAssumptionsJustification`. The physical struct contains only
`density_kgpm3` and `thickness_m`. Original measurements, including excluded
NaN values, stay in the assembly; the existing descriptive
`outcome.thicknessDiagnostics` does not choose the fitting policy or change
numerical acceptance. The row-wise model assumes locally uniform plate geometry
and a shared state/coefficient pair, not a globally heterogeneous plate solution.
The researcher must still justify A0 assignment, bandwidth, geometry and support.

Following the [scientific independence rule in PR #162](https://github.com/cpariona/Lamb-fundamental-solver/pull/162),
condition labels organize observations; mass, transmitted force and DIC strain
are not fitting inputs, priors, constraints or weights. Constitutive assumptions,
principal propagation, current thickness/density, A0 identification and model
support must be justified before PML inversions. No uncertainty estimates or
external stress/strain comparisons are generated by this workflow.
