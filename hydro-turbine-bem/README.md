# Portable Hydrokinetic Turbine — BEM Design Study

Willem Jaron · Mechanical Engineering, Georgia Tech
MATLAB R2025a · no toolbox dependencies · whole study runs in about 31 seconds

---

## What this is

A small river turbine, 0.5 m across, meant to be carried to a site and put out
200 W in a 2 m/s current. I sized the rotor, designed the blades from
Betz-optimum theory, wrote a Blade Element Momentum (BEM) solver to predict how
it performs, and then pushed that through to annual energy and a risk estimate.

Every number below comes out of the code, and every headline number gets
checked against a physical limit before it's reported.

The theory behind all of this — including a full derivation of the Betz limit,
which is where the 59.3% ceiling comes from — is in [THEORY.md](../THEORY.md).

| | |
|---|---|
| Rotor | 0.50 m diameter, 3 blades |
| Peak power coefficient C\_p | **0.423** — 71.4% of the Betz limit |
| Best tip-speed ratio / pitch | λ = 5.0, β = +1.0° |
| At the design point | 332 W shaft, **268 W electrical** at 2.0 m/s, 382 rpm |
| Rated / cut-in / cut-out | 250 W / 0.70 / 4.00 m/s |
| Annual energy | **1202 kWh/yr**, capacity factor 54.9% |
| Peak thrust | 275 N (this sizes the mooring) |
| Mass estimate | 10.3 kg against a 12 kg budget |
| P90 power / chance of clearing 200 W | 207 W / **93.5%** |

---

## Why I rewrote it

My first version of this project calculated turbine power like this:

```matlab
Eta   = eta_max * sind(Angle);          % "efficiency"
Power = Eta .* 0.5 .* rho .* A .* Vel.^3;
```

Four things are wrong with that, and fixing them is most of the work here.

**It isn't physics.** I asserted that efficiency equals `0.85·sin(β)`. That
climbs steadily across the whole range I plotted, so the "optimum blade angle"
it reported was just the right-hand edge of my axis. The model couldn't have
given any other answer.

**It broke the Betz limit.** A free-stream rotor can't pull more than
16/27 ≈ 59.3% of the kinetic energy flowing through its swept area. My model
let C\_p reach 0.85.

**Tip-speed ratio never appeared.** λ = ΩR/U is *the* parameter that governs an
axial-flow turbine. Without it there's no rotor speed and no torque, so there's
nothing to match a generator to.

**The scale was off by 200×.** At r = 0.5 m and 5 m/s the old script printed
about 41 kW — from a turbine I was describing everywhere else as a portable
200 W machine.

This version replaces that assertion with a solver, and then tries to break it.

---

## How the solver works

`bemSolve.m` splits the rotor into 40 rings. For each ring it sets the momentum
carried by the flow through that ring equal to the lift and drag on the blade
sections passing through it, then iterates the axial (*a*) and tangential
(*a′*) induction factors until they settle.

### Corrections, and where they come from

A plain BEM solver fails in three known ways. The fixes are standard ones out
of the wind energy literature. I implemented them and verified they behave,
but I didn't derive them, and it's worth being clear about which parts are
mine and which came from published work.

| What goes wrong | The fix | Source |
|---|---|---|
| Real rotors have a finite number of blades, so flow leaks around the tip and the outer blade makes less lift than 2-D theory predicts | Prandtl tip and hub loss factor | Standard; Manwell, *Wind Energy Explained*, ch. 3 |
| Above *a* ≈ 0.4, momentum theory predicts the flow behind the rotor reverses, which can't physically happen | Buhl's empirical thrust relation | Buhl (2005), NREL/TP-500-36834 |
| At startup the inner blade sections sit at 30–70° angle of attack, far outside normal airfoil data | Viterna–Corrigan flat-plate extension to ±180° | Viterna & Corrigan (1981) |

The Buhl correction is what caught my original mistake. Without it the solver
happily reports C\_p above the Betz limit, which is impossible, and that's the
signal that something is wrong.

Two things here are mine:

**Adaptive under-relaxation.** Near stall the iteration wouldn't settle, it
just oscillated. Backing the step size off when the error grows, and easing it
back up when the error falls, took convergence across the operating map from
56% to **97.8%**.

**The cavitation check.** This is what makes it a water turbine rather than a
rescaled wind turbine. Water boils at low pressure, and the suction side of a
blade is exactly where pressure drops. I compute
σ\_cav = (p\_atm + ρgh − p\_v)/(½ρV²\_rel) at every blade element and compare
it against the section's suction peak. Minimum margin is 0.46, and nothing
cavitates anywhere in the operating range.

### Checks that run first

| Check | Result |
|---|---|
| Nothing exceeds the Betz limit | **PASS** — max C\_p 0.4222 vs 0.5926 |
| Strip out drag and tip loss, does it recover actuator disc theory? | **PASS** — C\_p = 0.5701, 3.8% off 16/27; core *a* = 0.360 vs 1/3 |
| Grid convergence | **PASS** — order *p* = 1.52, 0.09% discretization error at 40 elements |
| Momentum closure per ring | **PASS** — largest residual 2.0 × 10⁻⁶ |

The second one is the check I trust most. If I delete drag, use enough blades
that tip loss disappears, and spin it fast, the solver has to land on the
textbook actuator disc answer. It does, within 3.8%.

---

## Pipeline

```
turbineConfig.m      every parameter, in one place
      |
bladeGeometry.m      Betz-optimum chord/twist -> straight-line fit you can build
      |
bemSolve.m           the solver  (sectionPolar.m supplies the +/-180 deg polar)
      |
performanceMap.m     Cp and Ct across tip-speed ratio and pitch
      |
      +-- sizeRotor.m      work backwards: what radius gives 200 W?
      +-- powerCurve.m     two-region control law -> P(v), rpm(v), pitch(v)
             |
             +-- annualEnergy.m   Weibull flow data -> kWh/yr, capacity factor
uncertaintyMC.m      600 Monte Carlo trials -> P50/P90 and what drives them
validateBEM.m        the four checks above
```

```bash
matlab -batch "runTurbineStudy"
```

That one command rebuilds every figure, table, and report in this folder from
`turbineConfig.m`. Nothing is entered by hand.

---

## Figures

### Performance map

![Cp performance map](figures/02_performance_map.png)

C\_p as a function of tip-speed ratio and pitch, plotted against the Betz
limit. This is the map you actually need to design a controller, because C\_p
is dimensionless — it doesn't change with flow speed. Sweeping velocity
instead, which is what my first version did, mixes up a property of the rotor
with the conditions it happens to be sitting in.

### Power curve and loads

![Power curve](figures/04_power_curve.png)

Below rated, the rotor tracks peak C\_p. Above rated, the blades pitch toward
feather to hold 250 W and protect the generator.

Worth noting: peak thrust hits at rated, not at cut-out, because feathering
sheds thrust as the flow speeds up. So the mooring gets sized by the 1.95 m/s
case, not the 4 m/s case. I wouldn't have guessed that without plotting it.

### Loading along the blade

![Spanwise loading](figures/03_spanwise_design_point.png)

Induction factors against the ideal *a* = 1/3, angle of attack against stall,
section L/D, loading, torque contribution, and cavitation margin. The outer
30% of the blade produces 46% of the torque, which tells you where the
structural work and surface finish are worth the effort.

### Verification

![Verification](figures/07_verification.png)

Grid convergence with Richardson extrapolation and the four-check scorecard.

### Uncertainty

![Uncertainty](figures/06_uncertainty.png)

600 Monte Carlo trials: the spread of output power, the exceedance curve, and
the ranking of what actually drives the variation.

Also in `figures/`: `01_blade_planform.png` (chord and twist, ideal vs.
buildable) and `05_annual_energy.png` (site resource against the power curve).
Everything is saved as both PNG and vector PDF.

---

## What I take away from it

**The 200 W target is met with room to spare.** 268 W at the design point.
A 0.216 m radius would have been enough; the 0.25 m rotor leaves 34% headroom.

**The site matters more than the hardware.** In the Monte Carlo, flow velocity
correlates with output at +0.83 — more than every manufacturing variable put
together. A 12% error in the river survey costs more power than a 4% error in
blade chord. That surprised me, and it changes where I'd spend the effort.

**Cavitation isn't the constraint.** The generator rating binds first, which is
the better problem to have. A generator you can swap; blade erosion you can't.

---

## Where this stops being valid

The lift and drag data is analytical (a linear curve plus a Viterna
extension), not XFOIL output or tunnel data at the Reynolds number this
actually runs at (about 2 × 10⁵ at 0.75R). So treat absolute C\_p as good to
roughly ±10%. Trends and optimum points are more reliable than the absolute
number.

Flow is assumed steady, uniform, and straight-on. No yaw, no shear across the
rotor, no free-surface effect, no blockage correction for a narrow channel.

The mass number is a scaling estimate, not a bill of materials from CAD.

Site Weibull parameters are representative values, not a survey of a real river.
