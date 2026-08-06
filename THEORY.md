# The Theory Behind Both Projects

Working notes — the derivations behind every method used in this repository,
with the numbers from my own results worked through so I can check each step.

Nothing here is memorized. Everything is derived from something I already know
(Newton's second law, Bernoulli, conservation of mass, the chain rule) or
clearly flagged as an empirical result from the literature.

---

# Part 1 — The Turbine

## 1.1 Where the power in a flow comes from

Start with mass flow through an area *A* at speed *v*:

    ṁ = ρAv          [kg/s]

Each kilogram of that fluid carries kinetic energy ½v². So power available is

    P = ṁ · ½v² = ½ρAv³

**The v³ is the whole story of this project.** Double the river speed and you
get eight times the power. This is why the Monte Carlo ranks flow velocity
above every manufacturing variable — nothing else in the equation is cubed.

**Check against my rotor.** R = 0.25 m, so A = πR² = 0.1963 m².
At v = 2 m/s in water (ρ = 999.1 kg/m³):

    P = 0.5 × 999.1 × 0.1963 × 2³ = 784.7 W

That's the total power in the water passing through my rotor disc. My turbine
extracts 332 W of it as shaft power. Ratio: 332/784.7 = 0.423 — which is
exactly the C_p the code reports. Good.

## 1.2 The power coefficient

    C_p = P_extracted / (½ρAv³)

It's a dimensionless efficiency: the fraction of the flow's kinetic energy the
rotor captures. Being dimensionless is what makes it useful — C_p depends only
on tip-speed ratio and pitch, not on how fast the river happens to be running.
That's why the performance map is plotted against λ rather than velocity.

## 1.3 Tip-speed ratio

    λ = ΩR / v

The speed of the blade tip divided by the speed of the oncoming flow.

**Check.** At my design point λ = 5, v = 2 m/s, R = 0.25 m:

    Ω = λv/R = 5 × 2 / 0.25 = 40 rad/s
    rpm = 40 × 60/(2π) = 382 rpm ✓

Why it matters physically: λ too low and the blades pass so slowly that most
of the flow slips between them untouched. λ too high and the blades are
effectively a solid disc — the flow goes around rather than through, and drag
losses climb because drag scales with the square of relative velocity. There's
an optimum in between, and for a 3-blade rotor it lands around λ = 5–7.

## 1.4 The Betz limit — full derivation

**This is the most important thing in the project and it's completely
derivable from first-year fluids.** A rotor cannot extract more than 59.3% of
the kinetic energy in the flow through it. Here's why.

Model the rotor as an "actuator disc": a thin disc that extracts energy without
any thickness or rotation. Assume steady, incompressible, inviscid flow.

Label three stations: **1** far upstream, **2** at the disc, **3** far
downstream. Because the disc slows the flow, the streamtube expands, and by
conservation of mass:

    ρA₁v₁ = ρA₂v₂ = ρA₃v₃

**Step 1 — thrust from momentum.** Force equals rate of change of momentum:

    T = ṁ(v₁ − v₃)  where  ṁ = ρA₂v₂

**Step 2 — thrust from pressure.** The disc is also a pressure jump:

    T = A₂(p₂⁺ − p₂⁻)

**Step 3 — Bernoulli on each side.** Can't apply it across the disc (energy is
being removed there), but can apply it upstream and downstream separately:

    upstream:    p₁ + ½ρv₁² = p₂⁺ + ½ρv₂²
    downstream:  p₂⁻ + ½ρv₂² = p₃ + ½ρv₃²

Far from the rotor pressure returns to atmospheric, so p₁ = p₃. Subtract:

    p₂⁺ − p₂⁻ = ½ρ(v₁² − v₃²)

**Step 4 — equate the two thrusts.**

    ρA₂v₂(v₁ − v₃) = ½ρA₂(v₁² − v₃²) = ½ρA₂(v₁ − v₃)(v₁ + v₃)

Divide out (v₁ − v₃):

    v₂ = (v₁ + v₃)/2

**The velocity at the disc is the average of upstream and downstream.** That's
a genuinely surprising result and it falls straight out of the algebra.

**Step 5 — define the axial induction factor.** Let

    v₂ = v₁(1 − a)

Then from Step 4, v₃ = v₁(1 − 2a). Note immediately: at a = 0.5 the downstream
velocity is zero, and above that it would be *negative* — flow running
backwards. That's the physical reason momentum theory breaks down at high *a*,
and why the Buhl correction exists.

**Step 6 — power.**

    P = T·v₂ = ½ρA(v₁² − v₃²) · v₁(1−a)

Substitute v₃ = v₁(1−2a):

    v₁² − v₃² = v₁²[1 − (1−2a)²] = v₁²(4a − 4a²) = 4a(1−a)v₁²

So:

    P = ½ρA · 4a(1−a)v₁² · v₁(1−a) = ½ρAv₁³ · 4a(1−a)²

Therefore:

    C_p = 4a(1 − a)²

**Step 7 — maximize.**

    dC_p/da = 4[(1−a)² − 2a(1−a)] = 4(1−a)(1 − 3a) = 0

Roots at a = 1 (trivial) and **a = 1/3**. Substituting:

    C_p,max = 4 × (1/3) × (2/3)² = 4/3 × 4/9 = 16/27 = 0.5926

**That's the Betz limit.** My rotor achieves 0.423, which is 71.4% of it.

The physical intuition: to extract energy you must slow the flow, but if you
slow it too much it stops going through your rotor at all. The optimum takes
exactly one third of the velocity.

> **The verification test that matters.** In `validateBEM.m` I delete drag, set
> the blade count to 200 so tip loss vanishes, and spin it at λ = 14. The
> solver has to reproduce this derivation. It returns C_p = 0.5701 (3.8% off
> 16/27) and core a = 0.360 (vs 1/3). That agreement is what tells me the
> solver is actually solving the right equations.

## 1.5 Blade element theory

Betz theory says what's *possible*. It says nothing about blades. For that,
look at a small radial slice of blade, at radius *r*, as an airfoil section.

Two velocity components hit it:

- **Axial:** v(1 − a) — the flow, slowed by induction
- **Tangential:** Ωr(1 + a′) — from rotation, where a′ is the tangential
  induction factor (the wake spins backwards, so the blade sees a bit extra)

The relative velocity the section actually feels:

    V_rel = √[ (v(1−a))² + (Ωr(1+a′))² ]

And the angle that flow arrives at:

    φ = arctan[ v(1−a) / (Ωr(1+a′)) ]

The angle of attack is that inflow angle minus however the blade is physically
twisted and pitched:

    α = φ − β

From α you look up lift and drag coefficients, then resolve them into
components normal and tangential to the rotor plane:

    C_n = C_l cos φ + C_d sin φ     (thrust direction)
    C_t = C_l sin φ − C_d cos φ     (torque direction — this makes power)

Note the minus sign in C_t. **Drag directly subtracts from torque.** That's why
lift-to-drag ratio matters so much, and why my design-point plot tracks L/D
along the span.

## 1.6 Putting them together — BEM

Here's the problem: to find the loads I need *a* and *a′*, but to find *a* and
*a′* I need the loads. Circular.

BEM resolves it by requiring both descriptions of the same annular ring to give
the same answer:

- **Momentum theory** on the ring gives thrust and torque as functions of a, a′
- **Blade element theory** gives thrust and torque from C_l, C_d, and geometry

Set them equal, and you get expressions for a and a′ that depend on a and a′.
Then iterate: guess, evaluate, update, repeat until nothing changes.

That's the entire method. `bemSolve.m` runs this loop over 40 rings until the
induction factors stop moving by more than 10⁻⁶.

**Why my version needed under-relaxation.** Near stall, feeding the new value
straight back in makes the iteration oscillate instead of settling — the
correction overshoots each time. So instead of `a = a_new`, I use
`a = a + relax × (a_new − a)`, taking only a fraction of each step, and shrink
that fraction whenever the error grows. That took the operating map from 56%
converged to 97.8%.

## 1.7 The three literature corrections

These I did **not** derive. They're empirical results and I'm citing them.

**Prandtl tip loss.** Real rotors have a finite number of blades. Between the
blades, high-pressure fluid leaks around the tip toward the low-pressure side,
so the outer blade produces less lift than 2-D theory predicts. Prandtl's
correction factor *F* (between 0 and 1) scales the momentum-theory loads. Same
thing happens at the hub. My rotor's hub is 15% of tip radius, so hub loss
matters more here than on a big wind turbine where it's negligible.

**Glauert / Buhl.** Section 1.4 showed momentum theory predicts reversed flow
above a = 0.5, which is impossible. In reality, a heavily loaded rotor enters
the "turbulent wake state" where the wake mixes with surrounding flow instead.
Glauert fitted an empirical curve to measured data in that regime; Buhl (2005)
published a version that stays smooth when tip loss is included. That's what I
use. *Reference: Buhl, NREL/TP-500-36834.*

**Viterna–Corrigan.** Normal airfoil data covers roughly −10° to +20° angle of
attack. At startup, inner blade sections sit at 30–70°, where the section
behaves like a flat plate rather than an airfoil. Viterna & Corrigan (1981)
give a way to extend the polar across the full ±180° range. Without it the
solver either won't converge or reports optimistic power at low λ.

## 1.8 Cavitation

Water boils when local pressure drops below its vapor pressure — at 15 °C
that's only 1706 Pa, about 1.7% of atmospheric. On a blade's suction side,
pressure drops exactly where the flow accelerates. Bubbles form, collapse
violently downstream, and pit the metal.

The cavitation number compares available pressure margin to dynamic pressure:

    σ = (p_atm + ρgh − p_vapor) / (½ρV²_rel)

where *h* is submergence depth. Cavitation starts when σ falls below the
magnitude of the section's minimum pressure coefficient. Deeper submergence
raises p and helps; higher relative velocity hurts (it's squared).

**My numbers.** At 0.4 m depth, minimum margin across the whole operating
envelope is 0.46, so nothing cavitates. **This is the one piece of physics that
genuinely distinguishes a water turbine from a wind turbine** — air doesn't
cavitate, so a rescaled wind turbine code would never check it.

## 1.9 Grid convergence and Richardson extrapolation

I split the blade into 40 elements. How do I know 40 is enough?

Run it with 10, 20, 40, 80, 160 elements and watch C_p. If the method is sound,
the answer should approach a limit as elements → ∞, with error shrinking like
h^p for some order p.

With three successive halvings you can solve for both p and the limit:

    p = ln|(f₃ − f₂)/(f₂ − f₁)| / ln(2)
    f_exact ≈ f₁ + (f₁ − f₂)/(2^p − 1)

**My results:** p = 1.52, extrapolated C_p = 0.42181, and at 40 elements the
discretization error is 0.09%. So 40 is plenty, and more elements would just
cost runtime.

---

# Part 2 — The Metrology Project

## 2.1 Waves on a string

Take a small element of string, length dx, mass μ dx, displaced slightly
sideways by y(x,t). Tension T pulls at each end, but at slightly different
angles because the string is curved.

For small displacements the net transverse force is the difference in the
vertical component of tension at the two ends:

    F = T(∂y/∂x)|ₓ₊dₓ − T(∂y/∂x)|ₓ = T (∂²y/∂x²) dx

Newton's second law on the element:

    μ dx (∂²y/∂t²) = T (∂²y/∂x²) dx

    → ∂²y/∂t² = (T/μ) ∂²y/∂x²

That's the wave equation, and comparing with the standard form
∂²y/∂t² = c² ∂²y/∂x² gives

    c = √(T/μ)      or rearranged:      T = μc²

**Which is why the experiment plots T against v² and reads μ off the slope.**
And why the line must pass through the origin — zero tension means no wave.

## 2.2 Propagating uncertainty (the GUM rule)

If a result q depends on measured quantities x and y, and the errors in x and y
are independent, then:

    u_q² = (∂q/∂x)² u_x² + (∂q/∂y)² u_y²

It's the chain rule, with terms combined in quadrature rather than added,
because independent random errors partly cancel rather than stacking.

**Applied to μ = m/L:**

    ∂μ/∂m = 1/L           ∂μ/∂L = −m/L²

    u_μ² = (1/L)² u_m² + (m/L²)² u_L²

Divide through by μ² = m²/L²:

    (u_μ/μ)² = (u_m/m)² + (u_L/L)²

**Relative uncertainties add in quadrature.** That's the form I use in
`fitLinearDensity.m`, and it's worth remembering as a general result for
anything built from a product or quotient.

*The GUM (JCGM 100:2008) is the international guide every calibration lab works
to. The math is just the above; the document mostly concerns how to classify
and report the components.*

## 2.3 Least squares through the origin

For a model y = mx with no intercept, minimize S = Σ(yᵢ − mxᵢ)²:

    dS/dm = −2Σxᵢ(yᵢ − mxᵢ) = 0    →    m = Σxᵢyᵢ / Σxᵢ²

With weights wᵢ:

    m = Σwᵢxᵢyᵢ / Σwᵢxᵢ²

**Why no intercept?** Because T = μv² has none. Fitting a free intercept spends
a degree of freedom fitting noise and biases the slope. My original code used
`polyfit(v2, T, 1)`, which does exactly that.

## 2.4 Errors in both variables

Ordinary least squares assumes x is known exactly. Here x = v² and v is
measured, so it isn't.

Propagating (section 2.2) through x = v²: ∂x/∂v = 2v, so **u_x = 2v·u_v**.

The effective-variance method folds that uncertainty into the weight. A point's
total uncertainty is its own y-error plus however much x-error the slope
converts into y-error:

    wᵢ = 1 / (u_yᵢ² + m² u_xᵢ²)

The slope appears in its own weights, so iterate: guess m, compute weights,
refit, repeat. It converges in a handful of passes.

## 2.5 Testing agreement — the Eₙ statistic

Two measurements of the same thing never match exactly. The question is whether
the gap is larger than the measurement uncertainty can explain.

    Eₙ = |μ_a − μ_b| / √(U_a² + U_b²)

where U = 2u is the expanded uncertainty (roughly a 95% interval). The
denominator is the combined uncertainty of the *difference*, again by
quadrature.

- **|Eₙ| ≤ 1** — gap is within what the uncertainties allow. They agree.
- **|Eₙ| > 1** — gap is too big to be measurement error. Something is wrong.

**My results: 46.7, 29.8, and 98.4.** Not marginal. Not close.

*ISO 13528 is the standard for proficiency testing between labs. Eₙ is its
standard agreement statistic — the point is that it's the accepted way to
answer "do these two results agree", rather than something I invented.*

## 2.6 Why R² fooled me

R² measures how much of the variation in y a fit explains:

    R² = 1 − SS_residual / SS_total

All three of my fits scored above 0.98. And all three were wrong.

The reason is that **R² only sees the points you handed it.** My three
tension/velocity pairs lie beautifully on a straight line through the origin —
they're internally consistent. R² has no way to know that the tension column is
scaled wrong by a factor of several hundred. It can't check units, it can't
check physics, and it can't compare against an independent measurement.

That's exactly what the Eₙ test does, and why the project needed it.

**This is the single most useful thing I took from the project:** a good fit
statistic tells you a model is self-consistent, not that it's true.

---

# Questions I should be able to answer

Working list. If I can't answer one from the sections above, I go back and
re-derive it.

**Turbine**
1. Why does power go as v³ and not v²? *(§1.1)*
2. Derive the Betz limit. Why 16/27 specifically? *(§1.4)*
3. What is a physically, and why does momentum theory break above a = 0.5? *(§1.4, §1.7)*
4. What's the tip-speed ratio and what happens if it's too high or too low? *(§1.3)*
5. Why does drag subtract from torque but add to thrust? *(§1.5)*
6. Why does BEM need iteration at all? *(§1.6)*
7. Why does a water turbine need a check that a wind turbine doesn't? *(§1.8)*
8. My C_p is 0.423. Is that good? *(71% of Betz; a well-built small rotor runs 0.35–0.45, utility wind turbines reach ~0.50)*
9. How do I know 40 blade elements is enough? *(§1.9)*
10. Why does peak thrust happen at rated rather than at cut-out? *(Above rated, blades feather to hold power, which sheds thrust as flow speeds up)*

**Metrology**
11. Derive v = √(T/μ). *(§2.1)*
12. Why must the fit pass through the origin? *(§2.3)*
13. Why do relative uncertainties add in quadrature rather than directly? *(§2.2)*
14. What does Eₙ tell you that percent difference doesn't? *(§2.5)*
15. Every fit had R² > 0.98 and every fit was wrong. How? *(§2.6)*

---

# Where to read more

- **Manwell, McGowan & Rogers, *Wind Energy Explained*** — ch. 3 covers actuator
  disc theory and BEM at exactly this level. This is an undergraduate text and
  it's the main source for the turbine project.
- **Hansen, *Aerodynamics of Wind Turbines*** — more compact, more mathematical.
  Good once ch. 3 of Manwell makes sense.
- **Buhl (2005), NREL/TP-500-36834** — the Glauert correction I use. Short and
  free from NREL.
- **JCGM 100:2008 (the GUM)** — free from BIPM. Sections 5 and Annex E are the
  parts that matter.
- **Fox & McDonald, *Introduction to Fluid Mechanics*** — control volume
  analysis, ch. 4, which is what the Betz derivation is built on.
