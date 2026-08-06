# String Linear Density — Two-Method Metrology Comparison

**Willem Jaron** · B.S. Mechanical Engineering, Georgia Institute of Technology
MATLAB R2025a · no toolbox dependencies · runs in ~20 s

---

## Summary

Two independent methods measure the same physical quantity — the linear mass
density μ of a string — and the study asks whether they agree in the formal
metrological sense, not merely whether the numbers look close.

| Method | Model | Information used |
|---|---|---|
| **Direct** (gravimetric) | μ = m / L | one mass, one length |
| **Dynamic** (wave speed) | T = μv², slope of a through-origin fit | three tension/velocity pairs |

**Result: the two methods disagree by factors of 375 to 919.** The study
reports this as a negative result, diagnoses its structure, and specifies the
re-measurement needed. It does not present a linear-density value it can
demonstrate is wrong.

---

## Why this is the interesting outcome

The original version of this analysis computed a percent difference between
the two methods, printed **99.7 %, 99.9 % and 99.8 %** in a results table, and
drew no conclusion. Those three numbers are the entire finding of the
experiment, and they were formatted as if they were a minor discrepancy.

A measurement pipeline should refuse to present a number it can show is
wrong. So this version adds the machinery to say *how* wrong, and *why*:

### 1. Uncertainty on every value

The direct method propagates instrument uncertainty by the GUM law:

    (u_μ/μ)² = (u_m/m)² + (u_L/L)²

The dynamic method uses **weighted least squares through the origin with
errors in both variables**. Three modelling choices are made explicitly:

- **No free intercept.** A non-zero intercept would be a tension that produces
  no wave motion, which the physics forbids. The intercept model is still
  fitted, but only as a diagnostic for systematic offsets such as pulley
  friction. *(The original code used `polyfit(v2, T, 1)`, which fits an
  intercept and biases the slope.)*
- **Errors in v as well as T.** Since x = v², u(x) = 2v·u(v). Ordinary least
  squares assumes an exact x and understates the slope uncertainty. Each point
  is weighted by 1/(u\_T² + μ²u\_x²), solved by iterating on μ.
- **Never deflate an uncertainty.** The reported value is the larger of the
  propagated measurement uncertainty and the observed scatter. With only one
  degree of freedom, a small residual is far more likely to be luck than
  genuine precision.

### 2. A real agreement test

Percent difference cannot say whether a gap is *meaningful*. This uses the
ISO 13528 normalised error, the standard interlaboratory comparison statistic:

    Eₙ = |μ_a − μ_b| / √(U_a² + U_b²),   U = 2u

|Eₙ| ≤ 1 means the methods agree within their stated uncertainties.

### 3. An automated data audit — `unitAudit.m`

When two methods disagree, the *structure* of the disagreement identifies the
fault. The audit compares the spread of the log-ratios across strings:

- **Scale error** — every string off by the same factor. Signature of a unit
  or calibration mistake in one instrument. Recoverable: one number fixes the
  whole data set.
- **Random error** — ratios scatter with no common factor. Per-measurement
  mistakes; not recoverable by rescaling.
- **Consistent** — all |Eₙ| ≤ 1, nothing to do.

---

## Results (as recorded)

| String | μ direct (kg/m) | μ dynamic (kg/m) | ratio | \|Eₙ\| | R²(origin) |
|---|---|---|---|---|---|
| Bright White | 1.642 × 10⁻³ ± 1.8 × 10⁻⁵ | 4.379 × 10⁻⁶ ± 8.5 × 10⁻⁷ | 375 | 46.7 | 0.9944 |
| Blue Monofilament | 9.756 × 10⁻⁴ ± 1.6 × 10⁻⁵ | 1.061 × 10⁻⁶ ± 2.2 × 10⁻⁷ | 919 | 29.8 | 0.9859 |
| Yarn | 3.528 × 10⁻³ ± 1.8 × 10⁻⁵ | 7.143 × 10⁻⁶ ± 1.3 × 10⁻⁶ | 494 | 98.4 | 0.9927 |

**Audit verdict: SCALE ERROR.** Common factor 554; log-ratio spread 0.46
against a 0.69 threshold.

Note the trap in that table: **R² > 0.98 for all three fits.** The dynamic
data is beautifully self-consistent and still completely wrong. R² measures
how well a line fits the points it was given; it says nothing about whether
those points mean what the label claims. That is the single most transferable
lesson in this project.

### Where the fault lies

| String | Recorded T (N) | Required T (N) for consistency |
|---|---|---|
| Bright White | 0.0010 – 0.0020 | 0.322 – 0.795 |
| Blue Monofilament | 0.0010 – 0.0018 | 0.711 – 1.804 |
| Yarn | 0.0010 – 0.0022 | 0.596 – 1.020 |

The required tensions are ordinary bench values — 0.3 to 1.8 N, i.e. 30 to
180 g of hanging mass. The recorded column is 0.1 to 0.2 **gram-force**, which
could not tension a string at all. The fault is therefore in the tension
column, not in the wave-speed measurements.

### Scale hypothesis (unverified)

Re-running with the tension column scaled by 554:

| String | \|Eₙ\| before | \|Eₙ\| after |
|---|---|---|
| Bright White | 46.7 | 0.8 ✓ |
| Blue Monofilament | 29.8 | 1.6 ✗ |
| Yarn | 98.4 | 0.3 ✓ |

A single scale factor brings two of three strings into agreement but not the
third. So there is a per-string problem *in addition to* the scale problem,
and rescaling alone does not rescue the data set. **The scaled values are not
reportable** — they are a hypothesis test, run to determine what kind of
re-measurement is needed, and `stringData.m` preserves the original numbers
verbatim rather than quietly "fixing" them.

---

## Recommended re-measurement

1. Confirm the units of the tension column against the original lab sheet.
   The most likely candidates are a hanging mass recorded in kg but entered as
   newtons, or a decimal-place slip in transcription.
2. Re-measure at least one string end to end to break the ambiguity.
3. Take **five or six** tensions per string rather than three. At n = 3 the
   fit has one degree of freedom, so the intercept diagnostic has essentially
   no statistical power and the scatter-based uncertainty is unreliable.
4. Use the direct method as the reference. It depends on only two
   measurements, both internally consistent, and gives values appropriate for
   string of this type.

---

## Files

```
stringData.m         measurements + declared instrument uncertainties + provenance
fitLinearDensity.m   both estimators, GUM propagation, effective-variance WLS,
                     intercept diagnostic, ISO 13528 En
unitAudit.m          scale-vs-random error discriminator
runStringStudy.m     master driver -> 4 figures, CSV, measurement report
```

```bash
matlab -batch "runStringStudy"
```

`stringData(k)` re-runs the whole study with the tension column scaled by `k`,
so once the correct units are confirmed the corrected result is one argument
away.

| Figure | Content |
|---|---|
| `01_wave_speed_regression.png` | T vs v² per string, 2-D error bars, through-origin fit with 95 % slope band |
| `02_residuals.png` | Standardised residuals against the ±2 consistency band |
| `03_method_comparison.png` | Both methods with expanded uncertainties (log scale), Eₙ agreement test |
| `04_data_audit.png` | Disagreement structure, recorded vs physically required tension |
