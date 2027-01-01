# mRLFE model context

This file governs only `src/+lamb/+models/+mrlfe/`. Cross-layer rules remain in
the repository root `AGENTS.md`.

## Request and ownership

The public solver consumes a canonical SI request: frequency in Hz, shear
modulus in Pa, shear viscosity in Pa*s, density in kg/m^3, full thickness in m,
and fluid sound speed in m/s. Keep public physical parameters distinct from
internal solver state and workflow aliases. Request resolution, numerical
preset resolution, validation, and requested/effective configuration must
remain explicit.

`tracking/mrlfeBuildSeed` owns the sole intentional cross-family dependency and
must obtain its seed through
`lamb.models.rayleigh_lamb.rlComputeFundamentalLambModes`. Core construction,
solvers or result builders must not create an alternate RL route.

## Numerical invariants

- The wavenumber k is a root of `det(M) = 0`. It is real without viscosity and
  complex with it. Do not replace it by the real k that minimizes a residual.
- Fields vary as `exp(1i*(omega*t - k*x))`, so that `imag(k) <= 0`. Report
  `omega/real(k)` as phase speed and `-imag(k)` as attenuation in Np/m.
- The mode is set by the public Rayleigh-Lamb seed at a frequency that depends
  only on the plate. `tracking/mrlfeFollowRoot` keeps it by continuity. Do not
  rank candidates or let the requested frequencies select the mode.
- A root is accepted only when it converges next to its prediction and makes M
  singular. If it is lost, the branch ends and `termination` reports it. Do not
  interpolate over it, smooth it or replace it.
- Preserve requested-frequency coverage, internal-grid precedence, numerical
  presets, and diagnostic override reporting. Presets set the step of the
  internal frequency grid, not the accuracy of each root.

## Limits

- The waves are bound to the plate, so the phase speed must be below the fluid
  sound speed, also at the seed frequency, where S0 travels at about twice the
  shear speed. Leaky waves are not followed.
- The names `A0Like` and `S0Like` describe the path from the Rayleigh-Lamb seed,
  not which side of the plate moves. In the plates studied with water the two
  modes stay apart (14 % or more) and at high frequency `A0Like` moves mainly the
  fluid side and `S0Like` the free side.
- With a fluid much lighter than the plate, such as air, both modes move both
  sides about equally and converge. Above omega*thickness/cT of about 18, with
  cT = sqrt(mu/rho), their complex wavenumbers differ by less than 0.2 %. Higher
  up they localize, with viscosity on either side, and the follower can exchange
  them. Production presets did so in one of the plates studied, from 43. Speed
  stays right within that difference. Attenuation is only certain to within 0.2 %
  of the wavenumber. Which side moves has to be checked with the mode shape.
  Do not add a mechanism to separate the modes: a measured speed cannot tell
  them apart.
- With strong damping `-imag(k)` can exceed `real(k)`. The root is still correct,
  but its phase speed is hardly measurable.

## Results

The result has one branch and no substitute for it. Preserve termination
evidence, quality evaluation, requested/effective configuration and the public
result schema. Unknown request fields are errors.

`solverRevision` in `mrlfeBuildFitProblem` keeps fits saved by an earlier solver
from being reused. Change it whenever the same request would give other speeds.
