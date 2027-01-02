# Lamb Fundamental Solver

MATLAB forward solvers and inverse-fitting tools for fundamental Lamb-wave
dispersion in soft materials. Maintained families are Rayleigh-Lamb A0/S0,
fluid-loaded mRLFE A0Like/S0Like, prestressed acoustoelastic IOP/HGO
`atlasA0`, and the independent Acoustoelastic α–γ (AE-αγ) formulation
(currently A0 only), following Li et al. (2022).

## Start

From the repository root:

```matlab
startup
runApp                 % Solver GUI
FitTool_GUI            % Independent fitting GUI
```

GUI requests use `executionProfile` (`Fast`, `Balanced`, or `Robust`). The
`robustness` compatibility alias is accepted only at app normalization
boundaries.

## Canonical APIs

| Family | Public operations |
| --- | --- |
| Rayleigh-Lamb | `lamb.models.rayleigh_lamb.rlDefaultParams`, `lamb.models.rayleigh_lamb.rlDefaultOptions`, `lamb.models.rayleigh_lamb.rlComputeFundamentalLambModes`, `lamb.models.rayleigh_lamb.approximations.rlComputeAnalyticalApproximations` |
| mRLFE | `lamb.models.mrlfe.mrlfeDefaultParameters`, `lamb.models.mrlfe.mrlfeDefaultOptions`, `lamb.models.mrlfe.mrlfeSolve` |
| AE IOP/HGO | `lamb.models.acoustoelastic_iop_hgo.aeDefaultOptions`, `lamb.models.acoustoelastic_iop_hgo.aeSolveBranch` |
| Acoustoelastic α–γ, AE-αγ (A0 only) | `lamb.models.acoustoelastic_alpha_gamma.aeAlphaGammaSolveDispersion`, `lamb.fitting.acoustoelastic_alpha_gamma.aeAlphaGammaFitDispersion`, `lamb.models.acoustoelastic_alpha_gamma.aeAlphaGammaInterpretModuli`, `lamb.models.acoustoelastic_alpha_gamma.aeAlphaGammaA0MasterCurve` |
| Fitting | `lamb.fitting.rayleigh_lamb.rlFitDispersionData`, `lamb.fitting.mrlfe.mrlfeFitDispersionData`, `lamb.fitting.acoustoelastic_iop_hgo.aeFitDispersionData` |
| Sweeps | `lamb.sweeps.runParametricSweep` |

Use MATLAB `help` on an entrypoint for its request, units, result, and validity
contract.

The AE-αγ formulation supports A0 with a direct linear SVD inversion,
independent of GUI and OCE. Optional [OCE integration](integrations/oce/README.md)
prepares observations for the native fitting families; the reviewed QH coordinator
and [human AE-αγ workflow](workflows/run_ae_alpha_gamma_oce_inversion.m) retain AE-αγ-specific contracts.
The [human RL workflow](workflows/run_rl_oce_inversion.m) uses native A0/S0 optimization and its
own physical configuration. Both workflows share original-observation selection,
current-input provenance, separate fitting/graphic masks and FIG/300-dpi TIF export.
They support QH targets and Pulse broadband observations without averaging by default.
See the [operational study contract](docs/oce_study_contract.md#maintained-human-rayleigh-lamb-inversion-workflow).
AE-αγ is not integrated into the fitting GUI. See the
[AE-αγ contract and usage](docs/models/acoustoelastic_alpha_gamma.md) for its
assumptions, fixed observation mask, units and identification limits.

GUI-independent native inverse presentation is owned by
[scientific visualization](visualization/README.md). Native RL A0/S0 diagnostics,
AE-αγ A0 diagnostics and reviewed
parameter trends consume stored native results without refitting, distinguish
accepted/rejected candidates, and export editable FIG plus 300-dpi TIF to an
explicit external output root. Other families retain their own scientific contracts.

### Production material support

Rayleigh-Lamb production supports `0.49 <= effective nu < 0.5`, including
effective Poisson ratio derived from Lamé parameters; the default is `0.4999`.
Material values are never clipped or substituted. Values below this interval
are outside the production-qualified RL domain, not physically impossible
materials. Generic elasticity utilities retain their broader mathematical
domain. Maintained mRLFE execution inherits this interval because its seed uses
the public RL solver; mRLFE retains its own physical dependence on `nu`.

Numerical qualification covers the maintained operational fundamental-mode
regime tested by this repository, not a mathematical proof for arbitrary
`Omega -> infinity`.

## Examples

Examples and studies are opt-in and are not added by `startup`:

```matlab
run('examples/rayleigh_lamb/basic/rlRunDefaultA0S0.m')
run('examples/mrlfe/basic/mrlfeRunDefault.m')
run('examples/acoustoelastic_iop_hgo/basic/aeRunAtlasBranch.m')
run('examples/rayleigh_lamb/fitting/rlFitDefaultA0.m')
```

Examples write no files. A study writes its tables, MAT, FIG and 300-dpi TIF to a
new folder per run, `<output root>/<model>/<task>/<run time>`. By default the
root is in the system temporary folder, for exploration. To keep results, set
`outputRoot` at the top of the study to an absolute folder outside the repository.
The MAT stores the parameters, options, results and the Git commit that ran.

## Validation

```matlab
clear functions;
startup;
addpath(fullfile(pwd, "tests", "runners"), "-end");
summary = run_regression_tests;
```

See [architecture](docs/repository/final_architecture.md) for ownership and
[validation](docs/repository/validation_status.md) for the gate contract.
