# Portable Hydrokinetic Turbine — Blade Element Momentum Design Study

**Willem Jaron** · B.S. Mechanical Engineering, Georgia Institute of Technology
MATLAB R2025a · no toolbox dependencies · full study runs in ~31 s

---

## Summary

Design and analysis of a man-portable, free-stream river turbine that delivers
**200 W electrical in a 2 m/s current**. The rotor is sized, its blades are
designed from Betz-optimum theory, its performance is computed with a Blade
Element Momentum (BEM) solver written from scratch, and the resulting power
curve is convolved with a site flow-duration distribution to give annual
energy. Every headline number is checked against a physical bound or a
verification test before it is reported.

### Headline results

| Quantity | Value |
|---|---|
| Rotor diameter | 0.50 m, 3 blades |
| Peak power coefficient **C\_p** | **0.423** (71.4 % of the Betz limit) |
| Optimal tip-speed ratio / pitch | λ = 5.0, β = +1.0° |
| Shaft power at design point | 332 W at 2.0 m/s, 382 rpm |
| Electrical power at design point | **268 W** (+34 % on the 200 W target) |
| Rated / cut-in / cut-out | 250 W / 0.70 / 4.00 m/s |
| Annual energy | **1202 kWh/yr**, capacity factor 54.9 % |
| Peak thrust (mooring design load) | 275 N |
| Estimated mass | 10.3 kg against a 12 kg portability budget |
| P90 power / P(meets 200 W) | 207 W / **93.5 %** |

---

## Why this version exists

The first version of this project computed turbine power from

```matlab
Eta   = eta_max * sind(Angle);          % "efficiency"
Power = Eta .* 0.5 .* rho .* A .* Vel.^3;
```

That model has four defects, and they are worth naming because avoiding them
is most of the engineering content here:

1. **It is not physics.** Efficiency was asserted to be `0.85·sin(β)`, which
   rises monotonically across the plotted range. The reported "optimum blade
   angle" was therefore just the right-hand edge of the axis — the model could
   not have produced any other answer.
2. **It violated the Betz limit.** A free-stream rotor cannot extract more
   than 16/27 ≈ 59.3 % of the kinetic flux through its swept area. The old
   model allowed C\_p up to 0.85.
3. **Tip-speed ratio was absent.** λ = ΩR/U is the governing parameter of every
   axial-flow turbine. Without it the model has no rotor speed, no torque, and
   nothing a generator or controller could be matched to.
4. **The scale was wrong by 200×.** At r = 0.5 m and 5 m/s the old script
   printed ~41 kW, from a device the portfolio described as a portable 200 W
   turbine.

This version replaces the assertion with a solver, and then tries to break it.

---

## Method

### Blade Element Momentum solver — `bemSolve.m`

The rotor is divided into 40 annular streamtubes. In each, the momentum-theory
loads on the streamtube are equated to the 2-D section loads on the blade
elements passing through it, and the axial (*a*) and tangential (*a′*)
induction factors are iterated to convergence.

Corrections included, each for a reason specific to this machine:

- **Prandtl tip *and* hub loss.** A 0.25 m rotor has a hub-to-tip ratio of
  0.15, so hub loss is not negligible the way it is at utility scale.
- **Buhl (2005) Glauert correction.** Momentum theory breaks down above
  *a* ≈ 0.4; without this the solver returns C\_p above the Betz limit.
- **Viterna–Corrigan post-stall polar.** Inner elements sit at 30–70° angle of
  attack during start-up. Without a full ±180° polar the solver either fails
  to converge or reports optimistic power at low λ.
- **Adaptive under-relaxation.** The *a*/*a′* fixed-point map is not a
  contraction near stall; the step size backs off when the residual grows.
  This lifted convergence across the operating map from 56 % to **97.8 %**.
- **Cavitation margin.** σ\_cav = (p\_atm + ρgh − p\_v)/(½ρV²\_rel) is checked
  against the section suction peak at every element. This is the check that
  separates a water turbine from a rescaled wind turbine.

### Verification — `validateBEM.m`

| Test | Result |
|---|---|
| No operating point exceeds Betz | **PASS** — max C\_p = 0.4222 vs 0.5926 |
| Drag-free, infinite-blade rotor recovers actuator-disc theory | **PASS** — C\_p = 0.5701 (3.8 % from 16/27), core *a* = 0.360 vs 1/3 |
| Spanwise grid convergence | **PASS** — observed order *p* = 1.52, discretisation error 0.09 % at 40 elements (Richardson extrapolated) |
| Annular momentum closure | **PASS** — max residual 2.0 × 10⁻⁶ |

A performance number nobody has tried to falsify is not a result. These run
before any figure in the study is produced.

---

## Pipeline

```
turbineConfig.m      all parameters, single source of truth
      |
bladeGeometry.m      Betz-optimum chord/twist -> manufacturable linear fit
      |
bemSolve.m           BEM solver  (sectionPolar.m supplies the +/-180 deg polar)
      |
performanceMap.m     Cp(lambda, beta) and Ct(lambda, beta) surfaces
      |
      +-- sizeRotor.m      invert Cp -> radius required for 200 W
      +-- powerCurve.m     2-region control law -> P(v), rpm(v), pitch(v)
             |
             +-- annualEnergy.m   Weibull flow duration -> AEP, capacity factor

uncertaintyMC.m      600-trial Monte Carlo -> P50/P90, sensitivity ranking
validateBEM.m        verification suite, runs before anything is reported
```

Run everything with:

```bash
matlab -batch "runTurbineStudy"
```

`runTurbineStudy.m` regenerates every figure, table and report in this
repository from `turbineConfig.m` alone. Nothing in the results is typed by
hand.

---

## Figures

| File | Content |
|---|---|
| `01_blade_planform.png` | Betz-optimum vs manufacturable chord and twist, local solidity |
| `02_performance_map.png` | C\_p(λ,β) surface and C\_p–λ curves against the Betz limit |
| `03_spanwise_design_point.png` | Induction factors, α, C\_l and L/D, spanwise loading, torque contribution, cavitation margin |
| `04_power_curve.png` | Power curve with control regions shaded, operating C\_p, rpm/pitch schedule, thrust envelope |
| `05_annual_energy.png` | Site Weibull resource against the power curve, and where the annual energy comes from |
| `06_uncertainty.png` | Monte Carlo distribution, exceedance curve, sensitivity ranking |
| `07_verification.png` | Grid-convergence study and verification scorecard |

All figures are written as both 200 dpi PNG and vector PDF.

---

## Engineering conclusions

- **The 200 W target is met with margin.** 268 W at the design point; a
  0.216 m radius would be sufficient, and the as-built 0.25 m rotor carries
  34 % headroom.
- **The design is resource-limited, not rotor-limited.** Monte Carlo
  sensitivity ranks flow velocity first by a wide margin (Spearman ρ = +0.83);
  every manufacturing variable combined moves the answer less. A ±12 % survey
  error on river speed costs more power than a ±4 % blade-chord tolerance.
  **Practical consequence: spend the effort on the site survey, not on blade
  tolerances.**
- **Cavitation does not bind.** Minimum margin 0.46 at 0.4 m submergence, and
  no cavitation anywhere in the operating envelope. The design is limited by
  the generator rating instead, which is the preferable failure mode.
- **The outer 30 % of span produces 46 % of the torque**, which is where
  structural and surface-finish effort belongs.
- **Peak thrust of 275 N occurs at rated, not at cut-out**, because pitch
  regulation sheds thrust above rated. The mooring is sized by the 1.95 m/s
  case, not the 4 m/s case — a result that is not obvious without the
  controlled power curve.

## Known limitations

- 2-D section polars are analytic (linear + Viterna), not from XFOIL or
  measured hydrofoil data at the relevant Reynolds number (Re ≈ 2 × 10⁵ at
  0.75R). Absolute C\_p is therefore good to roughly ±10 %, though trends and
  optima are reliable.
- Steady, uniform, axial inflow. No yaw, no wake shear, no free-surface
  proximity effect, no blockage correction.
- Mass estimate is a scaling model, not a CAD bill of materials.
- The site Weibull parameters are representative values, not a survey of a
  specific river.
