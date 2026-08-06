# Engineering Portfolio — Willem Jaron

B.S. Mechanical Engineering, Georgia Institute of Technology (expected 2027)
B.S. Physics, Oglethorpe University
wjaron3@gatech.edu · willemjaron.com

MATLAB engineering analysis projects. Each one runs end to end from a single
command, regenerates every figure and table it publishes, and states what it
cannot do as clearly as what it can.

---

## 1. [Portable Hydrokinetic Turbine — BEM Design Study](hydro-turbine-bem/)

Design and analysis of a man-portable river turbine that delivers 200 W
electrical in a 2 m/s current. Blade Element Momentum solver written from
scratch, with Prandtl tip and hub losses, the Buhl–Glauert correction, a
Viterna post-stall polar, and a cavitation check.

**C\_p = 0.423 (71 % of Betz) · 268 W at design point · 1202 kWh/yr ·
P(meets 200 W target) = 93.5 %**

Runs the full chain: geometry → C\_p(λ,β) map → rotor sizing → controlled
power curve → annual energy → Monte Carlo risk. Four independent verification
tests (Betz bound, actuator-disc recovery, grid convergence, momentum closure)
pass before any figure is produced.

> Key finding: the design is resource-limited, not rotor-limited. Flow-velocity
> uncertainty dominates the output (ρ = +0.83) over every manufacturing
> variable combined — so the engineering effort belongs in the site survey,
> not in blade tolerances.

**Skills:** rotor aerodynamics, iterative numerical solvers, verification and
validation, control-law design, probabilistic design, technical reporting.

---

## 2. [String Linear Density — Two-Method Metrology Comparison](string-density-metrology/)

Two independent methods measure the same quantity. The study asks whether they
agree in the formal metrological sense — GUM uncertainty propagation, weighted
least squares with errors in both variables, and the ISO 13528 normalised
error — then audits the disagreement to identify what kind of fault produced it.

**Verdict: SCALE ERROR. The two methods disagree by factors of 375–919.**

The interesting part is that the dynamic-method fits have R² > 0.98. The data
is beautifully self-consistent and still completely wrong, because R² measures
how well a line fits the points it was given and says nothing about whether
those points mean what the label claims. The study reports the negative
result, localises the fault to the tension column, and specifies the
re-measurement needed rather than publishing a number it can show is wrong.

**Skills:** measurement uncertainty, regression with errors in both variables,
hypothesis testing, root-cause analysis, engineering integrity.

---

## Running the code

MATLAB R2025a. Neither project requires an add-on toolbox — the two statistics
functions that would normally come from the Statistics and Machine Learning
Toolbox (`quantile`, `corr`) are implemented from scratch in
`uncertaintyMC.m`, so the studies reproduce on a bare install.

```bash
matlab -batch "cd hydro-turbine-bem/src;         runTurbineStudy"
matlab -batch "cd string-density-metrology/src;  runStringStudy"
```

Each writes to its own `figures/` (200 dpi PNG + vector PDF) and `results/`
(`.mat`, `.csv`, and a plain-text engineering report).

---

## How these projects are built

The same three rules apply to both:

1. **One source of truth for parameters.** `turbineConfig.m` and
   `stringData.m` hold every constant. Nothing is hard-coded downstream, so
   the whole study reruns from one edit.
2. **Verify before reporting.** Physical bounds and analytical limits are
   checked in code, not assumed. The turbine study will not publish a figure
   until the solver has reproduced actuator-disc theory and demonstrated grid
   convergence.
3. **Report the limitations.** Both READMEs end with what the analysis does
   not cover. A result whose validity range is unstated is not usable by
   anyone else.
