# Rayleigh-Lamb root certification

Independent verification tool for Rayleigh-Lamb (RL) roots. It is kept on the
branch `science/rl-certified-root-infrastructure` and is not part of the
production solver. By researcher decision (2026-12-30), it is not to be merged
into `main`.

## Purpose

Given a bracket, `rlCertifyDimensionalRoot` proves that it contains exactly one
root of the RL boundary determinant and returns intervals that enclose K, the
wavenumber k and the phase speed Cp. The proof uses decimal arithmetic with
outward rounding: a sign change establishes existence, a nonzero derivative
establishes uniqueness, and interval Newton steps narrow the enclosure.

Use it to:

- check individual roots of the production solver, or a change to that solver;
- decide whether a disputed root exists near a given value;
- produce reference values with a proven error bound.

| Function | Role |
| --- | --- |
| `rlInterval`, `rlPiInterval`, `rlEntireCS` | Interval arithmetic, bounds for pi, and entire cosine and sine functions |
| `rlBoundaryMatrix`, `rlBoundaryDeterminant` | Regular A/S boundary operator and its derivatives |
| `rlCertifyModeRoot`, `rlCertifyDimensionalRoot` | Certification in dimensionless and physical variables |
| `rlModeFieldComponents`, `rlReconstructModeField` | Displacement and stress fields of a root |
| `rlDegeneracyGerms` | Analytic nullity-two events. It does not classify numerical points |

## Use

`p` has scalar `mu` (Pa), `rho` (kg/m^3), `nu`, full `thickness` (m) and
`frequency` (Hz). The bracket is in K = k h, where h is half the thickness.

```matlab
startup
p = struct('mu', 25e3, 'rho', 1000, 'nu', 0.4999, ...
    'thickness', 1e-3, 'frequency', 3000);
Cp = 4.399341847072535;                      % m/s, A0 from main at 9258255a
K = 2*pi*p.frequency/Cp * p.thickness/2;
bracket = K + [-1, 1]*1e-9*max(K, 1e-3);
r = lamb.models.rayleigh_lamb.equations.rlCertifyDimensionalRoot( ...
    p, 'A', bracket, struct('precision', 50, 'terms', 48));
```

This example is certified in about 25 s and returns the same `Cp`.

Read `r.certified` and `r.reason` before using `r.KInterval`, `r.kInterval` or
`r.CpInterval`. A result that is not certified is not evidence that no root
exists.

## Limitations

- It does not search for roots, follow branches or identify modes. The caller
  supplies the bracket and the symmetry family, and labels the mode.
- It accepts -1 < nu < 0.5 and positive frequency. A bracket without a sign
  change, or in which the derivative interval contains zero, is not certified.
- It verifies the mathematical model of an isotropic elastic plate. It says
  nothing about whether that model describes a sample or a measurement.
- It is slow: about 25 s for the example above.
- Take the values to check from the solver in `main`, not from the solver in
  this branch. For the example, with 1, 2 and 3 kHz requested, the branch
  solver returned 3.4393 m/s at all three frequencies, and its value at 3 kHz
  was not certified. `main` returned 3.4393, 4.1130 and 4.3993 m/s.
- The branch starts from `70a4cd31` (2026-09-11) and does not follow `main`.
  Its two edited test runners no longer exist there.

## Evidence

Checked on 2026-12-30 with MATLAB R2024b on Windows, at `efa8294`.

| Check | Result |
| --- | --- |
| Interval primitives, regular matrix and field, degeneracy germs | Tests passed |
| Simple-root certification | Test passed in 90 s. It exercises 4 of the 18 stored references |
| Dimensional certification | All 13 cases passed: 10 in the test, which was stopped by an external time limit, and 3 in an equivalent script |
| Production solver at `9258255a` | 80 of 80 A0/S0 roots enclosed. Largest difference in Cp: 4 ULP |

The comparison with production covered mu = 25 and 60 kPa, nu = 0.49 and
0.4999, thickness = 0.3 and 1 mm, and five frequencies from 50 Hz to 12 kHz. It
used the root enclosure, at about 1.6 s per root with reduced field integration
(`integrationCells = 1`), and not the full certificate, which also requires a
nonzero field. With `integrationCells = 4`, that last step was not proven for
the A0 roots tested at 50 Hz.

**Not established**

- The stored references are described as results of an external 70- and
  100-digit campaign. The records of that campaign were not found, so their
  origin has not been verified independently.
- The complete test suite of the branch was not run.

`main` has its own 100-digit references for its supported range
(0.49 <= nu < 0.5). The tool did not improve the precision of the production
roots that were checked. It adds a proven enclosure and a wider range of nu.
