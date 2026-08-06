# Engineering Portfolio — Willem Jaron

Mechanical Engineering, Georgia Tech (B.S. expected 2027)
Physics, Oglethorpe University
wjaron3@gatech.edu · willemjaron.com

Two MATLAB projects. Both run from a single command and rebuild every figure
and number on this page, so nothing here is typed in by hand.

**[THEORY.md](THEORY.md)** has my working notes: the derivations behind every
method used here, worked through against my own results. Where I've used a
published correction rather than deriving something myself, it's cited.

---

## 1. [Portable Hydrokinetic Turbine](hydro-turbine-bem/)

I designed a small river turbine meant to put out 200 W in a 2 m/s current,
then wrote a Blade Element Momentum solver from scratch to find out whether it
actually would.

It does: **C\_p = 0.423** (71% of the Betz limit), **268 W** at the design
point, **1202 kWh/yr**, and a **93.5% chance** of clearing 200 W once
manufacturing tolerances and site variation are accounted for.

![Power curve and load envelope](hydro-turbine-bem/figures/04_power_curve.png)

The solver includes Prandtl tip and hub losses, the Buhl–Glauert correction,
a Viterna post-stall polar, and a cavitation check. From there the analysis
runs through rotor sizing, a two-region control law, annual energy from a
Weibull flow distribution, and a 600-trial Monte Carlo.

Four checks have to pass before any of that gets reported: the Betz limit,
recovery of actuator disc theory, grid convergence, and momentum closure.

The part I didn't expect: flow velocity swamps everything else. Its
correlation with output power is +0.83, higher than all the manufacturing
variables combined. A 12% error in the river survey costs more power than a
4% error in blade chord. If I built this, I'd spend the time on the survey.

*Rotor aerodynamics · iterative solvers · verification · control design ·
uncertainty analysis*

---

## 2. [String Linear Density](string-density-metrology/)

Two ways to measure the same thing, the mass per unit length of a string. I
wanted to know whether they agreed — not by eyeballing the numbers, but by
comparing the gap against the measurement uncertainty.

They don't agree. They're off by factors of 375 to 919.

![Method comparison and agreement test](string-density-metrology/figures/03_method_comparison.png)

So the project turned into figuring out why. I added GUM uncertainty
propagation, a weighted fit that accounts for error in both variables, and the
ISO 13528 agreement test. Then I wrote an audit that looks at how the
disagreement is spread across the three strings, which tells you whether one
instrument is miscalibrated or whether the measurements are just noisy.

Here's the thing that makes it worth reading: every one of those fits has
R² > 0.98. The data is beautifully consistent with itself and still completely
wrong. R² only tells you how well a line fits the points you gave it. It can't
tell you the points are mislabeled.

I reported the negative result and wrote down exactly what needs re-measuring,
rather than publishing a number I can show is wrong.

*Measurement uncertainty · regression with errors in both variables ·
root-cause analysis*

---

## Running the code

MATLAB R2025a. Neither project needs an add-on toolbox — the two Statistics
Toolbox functions I would have used (`quantile`, `corr`) are written out by
hand in `uncertaintyMC.m`, so both studies run on a bare install.

```bash
matlab -batch "cd hydro-turbine-bem/src;         runTurbineStudy"
matlab -batch "cd string-density-metrology/src;  runStringStudy"
```

Each writes to its own `figures/` (PNG and vector PDF) and `results/` (`.mat`,
`.csv`, and a plain-text report).

---

## How I built both of these

**Every parameter lives in one file.** `turbineConfig.m` and `stringData.m`
hold all the constants. Nothing is hard-coded further down, so changing one
number reruns the whole study.

**Check it before reporting it.** Physical limits get verified in code rather
than assumed. The turbine study won't produce a figure until the solver has
reproduced actuator disc theory and shown grid convergence.

**Say what it doesn't cover.** Both project pages end with the limitations.
If someone else is going to use a result, they need to know where it stops
being valid.
