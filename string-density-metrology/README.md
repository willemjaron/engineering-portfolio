# String Linear Density — Comparing Two Measurement Methods

Willem Jaron · Mechanical Engineering, Georgia Tech
MATLAB R2025a · no toolbox dependencies · runs in about 20 seconds

---

## What this is

Two independent ways to measure the same quantity: the mass per unit length
(μ) of a string.

| Method | Model | What it uses |
|---|---|---|
| **Direct** — weigh it | μ = m / L | one mass, one length |
| **Dynamic** — wave speed | T = μv², slope of a line through the origin | three tension/velocity pairs |

The question isn't "are the numbers close." It's whether they agree once you
account for how precisely each one was actually measured.

**They don't. They're off by factors of 375 to 919.**

So this project became about figuring out why, and writing down what needs
re-measuring — instead of publishing a number I can show is wrong.

---

## Why that's the interesting answer

My first version of this analysis calculated a percent difference between the
two methods, printed **99.7%, 99.9%, and 99.8%** in a table, and moved on.

Those three numbers *are* the result of the experiment. I had formatted them
like a rounding error.

So I rebuilt it to say how wrong, and why.

Two of the tools here come from measurement standards rather than from a
class I've taken: the **GUM** guide for combining uncertainties (JCGM 100:2008,
the international guide every calibration lab works to) and **ISO 13528** for
testing whether two results agree. Both are cited where they're used. The
underlying math is ordinary calculus and statistics — see
[THEORY.md](../THEORY.md) for the derivations.

### Uncertainty on every number

The direct method propagates instrument error using the GUM rule, which is
just the chain rule with the terms added in quadrature:

    (u_μ/μ)² = (u_m/m)² + (u_L/L)²

The dynamic method uses a weighted fit through the origin, with three choices
worth explaining:

**No intercept.** A non-zero intercept means tension that produces no wave
motion, which the physics doesn't allow. I still fit one, but only as a
diagnostic — if it comes out significant, something systematic is going on,
like friction at the pulley. *(My original code used `polyfit(v2, T, 1)`,
which fits an intercept and drags the slope with it.)*

**Error in v, not just T.** Since x = v², the uncertainty in x is 2v·u(v).
Ordinary least squares assumes x is exact, which understates how uncertain the
slope really is. Each point gets weighted by 1/(u\_T² + μ²u\_x²), solved by
iterating on μ.

**Don't shrink an uncertainty.** I report whichever is larger: the propagated
instrument error, or the observed scatter. With three points there's only one
degree of freedom, so a tight-looking fit is more likely luck than precision.

### An agreement test that means something

Percent difference can't tell you whether a gap matters. The ISO 13528
normalized error can:

    Eₙ = |μ_a − μ_b| / √(U_a² + U_b²),   U = 2u

|Eₙ| ≤ 1 means the two methods agree within their stated uncertainties. This
is the standard statistic labs use when comparing results against each other.

### An audit for what kind of mistake it is

When two methods disagree, *how* the disagreement is distributed tells you
what went wrong. `unitAudit.m` compares the ratios across the three strings:

- **Scale error** — every string off by roughly the same factor. That's a unit
  or calibration mistake in one instrument, and one number fixes everything.
- **Random error** — ratios scattered with no pattern. Individual mistakes,
  and rescaling won't save it.
- **Consistent** — all |Eₙ| ≤ 1, nothing to fix.

---

## Results as recorded

| String | μ direct (kg/m) | μ dynamic (kg/m) | ratio | \|Eₙ\| | R²(origin) |
|---|---|---|---|---|---|
| Bright White | 1.642 × 10⁻³ ± 1.8 × 10⁻⁵ | 4.379 × 10⁻⁶ ± 8.5 × 10⁻⁷ | 375 | 46.7 | 0.9944 |
| Blue Monofilament | 9.756 × 10⁻⁴ ± 1.6 × 10⁻⁵ | 1.061 × 10⁻⁶ ± 2.2 × 10⁻⁷ | 919 | 29.8 | 0.9859 |
| Yarn | 3.528 × 10⁻³ ± 1.8 × 10⁻⁵ | 7.143 × 10⁻⁶ ± 1.3 × 10⁻⁶ | 494 | 98.4 | 0.9927 |

**Audit says: scale error.** Common factor 554, with the ratios spread 0.46 in
log terms against a 0.69 threshold.

Now look at the last column. **Every fit has R² > 0.98.** The dynamic data is
beautifully consistent with itself and completely wrong at the same time. R²
only measures how well a line matches the points you handed it. It has no way
of knowing the points are mislabeled. That's the part of this project I'd
actually want to talk about.

### Where the problem is

| String | Recorded T (N) | T required to make sense |
|---|---|---|
| Bright White | 0.0010 – 0.0020 | 0.322 – 0.795 |
| Blue Monofilament | 0.0010 – 0.0018 | 0.711 – 1.804 |
| Yarn | 0.0010 – 0.0022 | 0.596 – 1.020 |

The tensions you'd need are ordinary bench values: 0.3 to 1.8 N, or 30 to
180 grams hanging on a string. What I recorded is 0.1 to 0.2 gram-force, which
wouldn't tension a string at all.

So the tension column is the problem. The wave-speed measurements are fine.

### Testing the scale theory

If I multiply the tension column by 554:

| String | \|Eₙ\| before | \|Eₙ\| after |
|---|---|---|
| Bright White | 46.7 | 0.8 ✓ |
| Blue Monofilament | 29.8 | 1.6 ✗ |
| Yarn | 98.4 | 0.3 ✓ |

Two of three come into agreement. The third doesn't. So there's a per-string
problem on top of the scale problem, and rescaling alone doesn't rescue the
data.

**Those scaled numbers aren't results.** They're a test I ran to work out what
kind of re-measurement is needed. `stringData.m` keeps the original values
exactly as recorded rather than quietly correcting them.

---

## What I'd do to fix it

1. Check the tension units against the original lab sheet. Most likely a
   hanging mass recorded in kg but entered as newtons, or a decimal slip when
   transcribing.
2. Re-measure at least one string start to finish, to settle it.
3. Take five or six tensions per string instead of three. At n = 3 there's one
   degree of freedom, so the intercept test has almost no power and the
   scatter-based uncertainty isn't trustworthy.
4. Treat the direct method as the reference. It only depends on two
   measurements, both of which are internally consistent and give sensible
   values for this kind of string.

---

## Figures

### The two methods side by side

![Method comparison](figures/03_method_comparison.png)

Both methods with expanded uncertainties on a log scale, plus the Eₙ test.
A percent difference can't tell you whether a gap is meaningful. Eₙ can.

### The regression

![Wave speed regression](figures/01_wave_speed_regression.png)

T against v² for each string, with error bars on both axes, the weighted fit
through the origin, and its 95% band. These are the fits with R² > 0.98 — which
is exactly the trap.

### The audit

![Data audit](figures/04_data_audit.png)

How the disagreement is distributed, and recorded tension against what the
physics requires. A roughly constant ratio across strings points at a scale
error rather than random mistakes.

Also in `figures/`: `02_residuals.png`.

---

## Files

```
stringData.m         the measurements, their uncertainties, and where they came from
fitLinearDensity.m   both methods, GUM propagation, weighted fit, ISO 13528 En
unitAudit.m          tells scale error apart from random error
runStringStudy.m     runs everything -> 4 figures, CSV, written report
```

```bash
matlab -batch "runStringStudy"
```

`stringData(k)` re-runs the whole study with the tension column multiplied by
`k`. Once I confirm the right units, the corrected result is one argument away.
