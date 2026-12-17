# Engineering Portfolio — Willem Jaron

B.S. Mechanical Engineering, Georgia Tech · Expected Dec 2027
B.S. Physics, Oglethorpe University · Expected Dec 2027
wjaron3@gatech.edu · willemjaron.com

Two MATLAB projects, each in its own repo. Both run from a single command and
rebuild every figure and number on their pages, so nothing there is typed in by
hand. Each repo has a THEORY.md with my working notes: the derivations behind
every method, worked through against my own results. Where I've used a
published correction rather than deriving something myself, it's cited.

The portfolio as a document: [PDF](Willem_Jaron_Engineering_Portfolio_2026.pdf).

---

## 1. [Portable Hydrokinetic Turbine](https://github.com/willemjaron/hydro-turbine-bem)

I designed a small river turbine meant to put out 200 W in a 2 m/s current,
then wrote a Blade Element Momentum solver from scratch to find out whether it
actually would.

It does: **C\_p = 0.423** (71% of the Betz limit), **268 W** at the design
point, **1202 kWh/yr**, and a **93.5% chance** of clearing 200 W once
manufacturing tolerances and site variation are accounted for.

![Power curve and load envelope](https://github.com/willemjaron/hydro-turbine-bem/raw/main/figures/04_power_curve.png)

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

## 2. [String Linear Density](https://github.com/willemjaron/string-density-metrology)

Two ways to measure the same thing, the mass per unit length of a string. I
wanted to know whether they agreed — not by eyeballing the numbers, but by
comparing the gap against the measurement uncertainty.

They don't agree. They're off by factors of 375 to 919.

![Method comparison and agreement test](https://github.com/willemjaron/string-density-metrology/raw/main/figures/03_method_comparison.png)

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
git clone https://github.com/willemjaron/hydro-turbine-bem
git clone https://github.com/willemjaron/string-density-metrology
matlab -batch "cd hydro-turbine-bem/src;         runTurbineStudy"
matlab -batch "cd string-density-metrology/src;  runStringStudy"
```

Each writes to its own `figures/` (PNG and vector PDF) and `results/` (`.mat`,
`.csv`, and a plain-text report).

To rebuild the portfolio document, clone both study repos next to this one and
run `python3 tools/build_portfolio.py`.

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
