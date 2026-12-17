#!/usr/bin/env python3
"""Build Willem Jaron's engineering portfolio document."""

import os
import sys
from docx import Document
from docx.shared import Pt, Inches, RGBColor
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.enum.section import WD_SECTION
from docx.oxml.ns import qn
from docx.oxml import OxmlElement
from PIL import Image

# This repo's root folder (the parent of tools/).
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# The two studies live in their own repos. Clone them next to this one, or
# point PORTFOLIO_PROJECTS at the folder that holds them.
PROJECTS = os.environ.get("PORTFOLIO_PROJECTS", os.path.dirname(ROOT))

# The repository is public, so the default build carries email and website
# only -- a phone number in a committed file gets scraped. Build the
# full-contact version for direct applications with:
#     python3 build_portfolio.py --with-phone
# which writes OUTSIDE the repo so it can never be committed by accident.
# The number itself lives in tools/contact.local.txt, which .gitignore
# excludes, so it never enters the repository history. Falls back to the
# PORTFOLIO_PHONE environment variable.
_local = os.path.join(os.path.dirname(os.path.abspath(__file__)), "contact.local.txt")
if os.path.exists(_local):
    PHONE = open(_local).read().strip()
else:
    PHONE = os.environ.get("PORTFOLIO_PHONE", "").strip()

INCLUDE_PHONE = "--with-phone" in sys.argv and bool(PHONE)
if "--with-phone" in sys.argv and not PHONE:
    sys.exit("--with-phone given but no number found: create "
             "tools/contact.local.txt or set PORTFOLIO_PHONE")

if INCLUDE_PHONE:
    OUT = os.path.join(os.path.dirname(ROOT),
                       "Willem_Jaron_Engineering_Portfolio_2026_with-phone.docx")
else:
    OUT = os.path.join(ROOT, "Willem_Jaron_Engineering_Portfolio_2026.docx")

CONTACT = "  ·  ".join(x for x in [
    "wjaron3@gatech.edu",
    PHONE if INCLUDE_PHONE else None,
    "willemjaron.com",
    "linkedin.com/in/willemjaron",
] if x)

NAVY = RGBColor(0x1F, 0x3A, 0x5F)
GREY = RGBColor(0x55, 0x55, 0x55)
ACCENT = RGBColor(0xB3, 0x3A, 0x11)

CONTENT_WIDTH = 6.9  # inches, Letter with 0.8" margins


def set_cell_bg(cell, hexcolor):
    tcPr = cell._tc.get_or_add_tcPr()
    shd = OxmlElement('w:shd')
    shd.set(qn('w:val'), 'clear')
    shd.set(qn('w:color'), 'auto')
    shd.set(qn('w:fill'), hexcolor)
    tcPr.append(shd)


def bottom_border(paragraph, size=8, color="1F3A5F"):
    pPr = paragraph._p.get_or_add_pPr()
    pbdr = OxmlElement('w:pBdr')
    bottom = OxmlElement('w:bottom')
    bottom.set(qn('w:val'), 'single')
    bottom.set(qn('w:sz'), str(size))
    bottom.set(qn('w:space'), '2')
    bottom.set(qn('w:color'), color)
    pbdr.append(bottom)
    pPr.append(pbdr)


def para(doc, text="", size=10, bold=False, italic=False, color=None,
         space_before=0, space_after=4, align=None, font="Calibri"):
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(space_before)
    p.paragraph_format.space_after = Pt(space_after)
    if align is not None:
        p.alignment = align
    if text:
        r = p.add_run(text)
        r.font.size = Pt(size)
        r.font.bold = bold
        r.font.italic = italic
        r.font.name = font
        if color is not None:
            r.font.color.rgb = color
    return p


def section_heading(doc, text):
    p = para(doc, text.upper(), size=11.5, bold=True, color=NAVY,
             space_before=13, space_after=3)
    bottom_border(p)
    # A heading stranded at the foot of a page reads as a formatting mistake.
    p.paragraph_format.keep_with_next = True
    return p


def sub_heading(doc, text):
    p = para(doc, text, size=10, bold=True, color=NAVY,
             space_before=8, space_after=2)
    p.paragraph_format.keep_with_next = True
    return p


def bullet(doc, text, bold_lead=None, size=9.5):
    p = doc.add_paragraph(style='List Bullet')
    p.paragraph_format.space_before = Pt(0)
    p.paragraph_format.space_after = Pt(2)
    p.paragraph_format.left_indent = Inches(0.22)
    if bold_lead:
        r = p.add_run(bold_lead)
        r.font.size = Pt(size)
        r.font.bold = True
        r.font.name = "Calibri"
    r = p.add_run(text)
    r.font.size = Pt(size)
    r.font.name = "Calibri"
    return p


def add_image(doc, path, width_in=CONTENT_WIDTH, caption=None):
    if not os.path.exists(path):
        return
    p = doc.add_paragraph()
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p.paragraph_format.space_before = Pt(6)
    p.paragraph_format.space_after = Pt(2)
    p.add_run().add_picture(path, width=Inches(width_in))
    if caption:
        c = para(doc, caption, size=8, italic=True, color=GREY,
                 align=WD_ALIGN_PARAGRAPH.CENTER, space_after=8)
    return p


def set_grid(table, col_widths):
    """Pin the table layout. Setting only cell widths leaves the renderer free
    to fall back on the inferred grid, which squashes the first row."""
    tbl = table._tbl
    tblPr = tbl.find(qn('w:tblPr'))
    total = int(round(sum(col_widths) * 1440))

    # Child order inside tblPr is schema-enforced: tblW ... tblLayout ...
    # tblLook. Appending puts tblLayout after tblLook, which renderers
    # silently ignore, so insert each element at the right position.
    tblW = tblPr.find(qn('w:tblW'))
    if tblW is None:
        tblW = OxmlElement('w:tblW')
        tblPr.insert(0, tblW)
    tblW.set(qn('w:w'), str(total))
    tblW.set(qn('w:type'), 'dxa')

    layout = OxmlElement('w:tblLayout')
    layout.set(qn('w:type'), 'fixed')
    tblLook = tblPr.find(qn('w:tblLook'))
    if tblLook is not None:
        tblLook.addprevious(layout)
    else:
        tblPr.append(layout)

    old = tbl.find(qn('w:tblGrid'))
    if old is not None:
        tbl.remove(old)
    grid = OxmlElement('w:tblGrid')
    for w in col_widths:
        gc = OxmlElement('w:gridCol')
        gc.set(qn('w:w'), str(int(round(w * 1440))))
        grid.append(gc)
    tblPr.addnext(grid)


def results_table(doc, rows, col_widths, header=None):
    ncols = len(col_widths)
    table = doc.add_table(rows=0, cols=ncols)
    table.style = 'Table Grid'
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    table.autofit = False
    set_grid(table, col_widths)

    def fill(cells, values, bold=False, bg=None, size=9):
        for cell, val, w in zip(cells, values, col_widths):
            cell.width = Inches(w)
            cell.text = ""
            cp = cell.paragraphs[0]
            cp.paragraph_format.space_before = Pt(1.5)
            cp.paragraph_format.space_after = Pt(1.5)
            r = cp.add_run(val)
            r.font.size = Pt(size)
            r.font.bold = bold
            r.font.name = "Calibri"
            if bg:
                set_cell_bg(cell, bg)

    if header:
        fill(table.add_row().cells, header, bold=True, bg="1F3A5F")
        for cell in table.rows[0].cells:
            for p in cell.paragraphs:
                for r in p.runs:
                    r.font.color.rgb = RGBColor(0xFF, 0xFF, 0xFF)

    for i, row in enumerate(rows):
        fill(table.add_row().cells, row,
             bg="F2F5F9" if i % 2 == 0 else None)

    # Keep every row intact, and repeat the header if a table does span pages.
    for ri, row in enumerate(table.rows):
        trPr = row._tr.get_or_add_trPr()
        trPr.append(OxmlElement('w:cantSplit'))
        if header and ri == 0:
            trPr.append(OxmlElement('w:tblHeader'))
    return table


# ----------------------------------------------------------------------
doc = Document()

# Page setup: US Letter, 0.8" margins
sec = doc.sections[0]
sec.page_width = Inches(8.5)
sec.page_height = Inches(11)
for attr in ("left_margin", "right_margin"):
    setattr(sec, attr, Inches(0.8))
sec.top_margin = Inches(0.7)
sec.bottom_margin = Inches(0.7)

style = doc.styles['Normal']
style.font.name = 'Calibri'
style.font.size = Pt(10)

# ============================ HEADER ==================================
p = para(doc, "WILLEM JARON", size=24, bold=True, color=NAVY,
         align=WD_ALIGN_PARAGRAPH.CENTER, space_after=1)
para(doc, "Mechanical Engineering  ·  Georgia Institute of Technology",
     size=11, color=GREY, align=WD_ALIGN_PARAGRAPH.CENTER, space_after=1)
p = para(doc, CONTACT,
         size=9, color=GREY, align=WD_ALIGN_PARAGRAPH.CENTER, space_after=2)
bottom_border(p, size=12)

# ========================= SUMMARY ====================================
section_heading(doc, "Profile")
para(doc,
     "Mechanical engineering student with a physics background and four "
     "engineering internships across construction, energy, and prototyping. "
     "Focused on sustainable energy systems and the numerical modelling behind "
     "them. The projects below are built to engineering-analysis standards: "
     "every result is reproducible from source, checked against a physical "
     "limit or an analytical solution before it is reported, and published "
     "with its uncertainty and its limitations stated.",
     size=10, space_after=2)

# ========================= EDUCATION ==================================
section_heading(doc, "Education")
results_table(doc, [
    ["Georgia Institute of Technology", "B.S. Mechanical Engineering", "Expected Dec 2027", "GPA 3.26"],
    ["Oglethorpe University", "B.S. Physics", "Expected Dec 2027", "GPA 3.30"],
], col_widths=[2.5, 2.2, 1.2, 1.0])

# ===================== FEATURED PROJECT 1 =============================
section_heading(doc, "Featured Project 1 — Portable Hydrokinetic Turbine")
para(doc, "Blade Element Momentum design study  ·  MATLAB R2025a  ·  ~1,400 lines, 9 modules",
     size=9, italic=True, color=ACCENT, space_after=4)

para(doc,
     "Design and analysis of a man-portable, free-stream river turbine that "
     "delivers 200 W electrical in a 2 m/s current. A Blade Element Momentum "
     "solver written from scratch computes rotor performance; the result is "
     "carried through rotor sizing, a controlled power curve, annual energy, "
     "and a Monte Carlo risk assessment.",
     size=9.5, space_after=5)

results_table(doc, [
    ["Peak power coefficient Cₚ", "0.423  (71% of the Betz limit)"],
    ["Optimal tip-speed ratio / pitch", "λ = 5.0,  β = +1.0°"],
    ["Design point", "332 W shaft, 268 W electrical at 2.0 m/s, 382 rpm"],
    ["Rotor", "0.50 m diameter, 3 blades, 10.3 kg (12 kg budget)"],
    ["Annual energy", "1,202 kWh/yr,  capacity factor 54.9%"],
    ["Peak thrust (mooring design load)", "275 N, occurring at rated — not at cut-out"],
    ["Probability of meeting 200 W target", "93.5%   (P90 = 207 W, 600 Monte Carlo trials)"],
], col_widths=[2.7, 4.2], header=["Result", "Value"])

para(doc, "", size=4, space_after=2)
sub_heading(doc, "Method")
bullet(doc, "equates momentum-theory loads on 40 annular streamtubes to 2-D "
            "section loads on the blade elements, iterating axial and tangential "
            "induction factors to a 10⁻⁶ tolerance.",
       bold_lead="BEM solver ")
bullet(doc, "Prandtl tip and hub losses; Buhl (2005) Glauert correction for the "
            "turbulent-wake state; Viterna–Corrigan post-stall polar over the "
            "full ±180° angle-of-attack range.",
       bold_lead="Corrections: ")
bullet(doc, "the a/a′ fixed-point map is not a contraction near stall. An "
            "adaptive scheme that backs off when the residual grows raised "
            "convergence across the operating map from 56% to 97.8%.",
       bold_lead="Adaptive under-relaxation: ")
bullet(doc, "σ_cav checked against the section suction peak at every blade "
            "element — the analysis that separates a water turbine from a "
            "rescaled wind turbine. Minimum margin 0.46; no cavitation anywhere "
            "in the envelope.",
       bold_lead="Cavitation margin: ")
bullet(doc, "blades pitch to feather above rated to hold 250 W, protecting the "
            "generator and the blade roots.",
       bold_lead="Two-region control law: ")

sub_heading(doc, "Verification — run before any result is published")
results_table(doc, [
    ["No operating point exceeds the Betz limit", "PASS", "max Cₚ = 0.4222 vs 0.5926"],
    ["Drag-free, infinite-blade rotor recovers actuator-disc theory", "PASS", "Cₚ = 0.5701 (3.8% from 16/27), core a = 0.360 vs 1/3"],
    ["Spanwise grid convergence (Richardson extrapolation)", "PASS", "observed order p = 1.52, error 0.09%"],
    ["Annular momentum closure", "PASS", "max residual 2.0 × 10⁻⁶"],
], col_widths=[3.3, 0.7, 2.9], header=["Test", "Result", "Measured"])

add_image(doc, os.path.join(PROJECTS, "hydro-turbine-bem/figures/02_performance_map.png"),
          width_in=CONTENT_WIDTH,
          caption="Cₚ(λ, β) performance surface and Cₚ–λ characteristic, "
                  "plotted against the Betz limit. This map — not a velocity sweep — is what a "
                  "controls engineer needs to fix the operating line.")

add_image(doc, os.path.join(PROJECTS, "hydro-turbine-bem/figures/04_power_curve.png"),
          width_in=5.9,
          caption="Controlled power curve with regions shaded, operating Cₚ, the rpm and pitch "
                  "schedule, and the thrust envelope that sizes the mooring.")

sub_heading(doc, "Engineering conclusions")
bullet(doc, "Monte Carlo sensitivity ranks flow velocity first by a wide margin "
            "(Spearman ρ = +0.83) — above every manufacturing variable combined. "
            "A ±12% error in the river survey costs more power than a ±4% blade-chord "
            "tolerance, so the engineering effort belongs in the site survey.",
       bold_lead="The design is resource-limited, not rotor-limited. ")
bullet(doc, "Pitch regulation sheds thrust above rated, so the mooring is sized by "
            "the 1.95 m/s case rather than the 4 m/s case — a result that is not "
            "visible without the controlled power curve.",
       bold_lead="Peak thrust occurs at rated, not at cut-out. ")
bullet(doc, "The generator rating binds before cavitation does, which is the "
            "preferable failure mode for a field-serviceable machine.",
       bold_lead="Cavitation does not limit the design. ")

sub_heading(doc, "Stated limitations")
para(doc,
     "2-D section polars are analytic rather than XFOIL or measured hydrofoil data "
     "at Re ≈ 2 × 10⁵, so absolute Cₚ is good to roughly ±10% while trends and "
     "optima are reliable. Inflow is steady, uniform, and axial — no yaw, wake shear, "
     "free-surface proximity, or blockage correction. The mass figure is a scaling "
     "model, not a CAD bill of materials.",
     size=9, color=GREY, space_after=2)

# ===================== FEATURED PROJECT 2 =============================
section_heading(doc, "Featured Project 2 — String Linear Density Metrology")
para(doc, "Two-method comparison with formal uncertainty analysis  ·  MATLAB R2025a",
     size=9, italic=True, color=ACCENT, space_after=4)

para(doc,
     "Two independent methods measure the same physical quantity — the linear mass "
     "density of a string. The study asks whether they agree in the formal "
     "metrological sense rather than whether the numbers look close, then audits the "
     "disagreement to identify what kind of fault produced it.",
     size=9.5, space_after=5)

results_table(doc, [
    ["Direct (gravimetric)", "μ = m / L", "GUM law of propagation of uncertainty"],
    ["Dynamic (wave speed)", "T = μ v²", "Weighted least squares through the origin, errors in both variables"],
    ["Agreement test", "Eₙ ≤ 1", "ISO 13528 normalised error, the standard interlaboratory statistic"],
], col_widths=[1.7, 1.3, 3.9], header=["Method", "Model", "Treatment"])

para(doc, "", size=4, space_after=2)
para(doc, "Result: the two methods disagree by factors of 375 to 919.",
     size=10.5, bold=True, color=ACCENT, space_before=6, space_after=3)

para(doc,
     "The study reports this negative result, localises the fault, and specifies the "
     "re-measurement needed. It does not publish a linear-density value it can "
     "demonstrate is wrong. An automated audit compares the spread of the log-ratios "
     "across strings to distinguish a recoverable scale error — one instrument "
     "mis-calibrated, fixable with a single number — from unrecoverable per-measurement "
     "error. Verdict: SCALE ERROR, common factor 554, log-spread 0.46 against a 0.69 "
     "threshold. The tensions required for physical consistency are ordinary bench "
     "values of 0.3–1.8 N; the recorded column is 0.1–0.2 gram-force, which could not "
     "tension a string at all.",
     size=9.5, space_after=5)

add_image(doc, os.path.join(PROJECTS, "string-density-metrology/figures/03_method_comparison.png"),
          width_in=CONTENT_WIDTH,
          caption="Both methods with expanded uncertainties on a log scale, and the Eₙ "
                  "agreement test. Percent difference cannot say whether a gap is meaningful; Eₙ can.")

para(doc,
     "The instructive detail: every dynamic-method fit has R² > 0.98. The data is "
     "beautifully self-consistent and still completely wrong, because R² measures how "
     "well a line fits the points it was given and says nothing about whether those "
     "points mean what the label claims.",
     size=9.5, bold=False, space_before=4, space_after=2)

# ========================= EXPERIENCE =================================
section_heading(doc, "Engineering Experience")

exp = [
    ("Duininck Golf — Field Engineering Intern", "Summer 2025 · Savannah, GA",
     "Supervised crews of up to 10; operated heavy machinery; applied surveying and "
     "grading techniques that reduced project delays by 15%."),
    ("GJ Gardner Homes — Construction Engineering Intern", "Summer 2024 · Naples/Orlando, FL",
     "Evaluated and inspected 20+ home builds; identified structural and process "
     "improvements that cut rework by 10%; supported workflow planning that improved "
     "daily site productivity."),
    ("Lagshot Golf — Prototype Engineering Intern", "Summer 2022 · Naples, FL",
     "Optimised prototype assembly, reducing material waste 12% and cycle time by "
     "20 minutes per unit; ran product testing with golfers that improved durability 30%."),
    ("Stantec — Civil Engineering Intern", "Summer 2021 · Naples, FL",
     "Supported design and inspection of 3 municipal water infrastructure projects "
     "serving 25,000+ residents."),
]
for title, meta, body in exp:
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(6)
    p.paragraph_format.space_after = Pt(0)
    r = p.add_run(title)
    r.font.size = Pt(10)
    r.font.bold = True
    r.font.name = "Calibri"
    p.paragraph_format.keep_with_next = True
    m = para(doc, meta, size=8.5, italic=True, color=GREY, space_after=1)
    m.paragraph_format.keep_with_next = True
    para(doc, body, size=9.5, space_after=2)

# ========================= SKILLS =====================================
section_heading(doc, "Technical Skills")
results_table(doc, [
    ["Modelling & analysis", "Blade Element Momentum, actuator-disc theory, statics, thermodynamics, "
                             "fluid mechanics, wave mechanics"],
    ["Numerical methods", "Iterative fixed-point solvers, under-relaxation, root finding, weighted "
                          "least squares, Richardson extrapolation, Monte Carlo"],
    ["Verification & metrology", "Grid-convergence studies, analytical-limit recovery, GUM uncertainty "
                                 "propagation, ISO 13528 agreement testing"],
    ["Software", "MATLAB (advanced), Python, SolidWorks, AutoCAD, Excel"],
    ["Practice", "Reproducible analysis pipelines, single-source-of-truth configuration, "
                 "technical reporting, design review"],
], col_widths=[1.7, 5.2])

# ===================== LEADERSHIP =====================================
section_heading(doc, "Leadership & Affiliations")
bullet(doc, "President & Co-founder, Oglethorpe 6th Man Club — grew it into the largest "
            "club on campus; organised the Petey's Madness rallies.")
bullet(doc, "NCAA Leadership Forum participant; Athletics President's Advisory Council.")
bullet(doc, "Member, ASME and the American Nuclear Society.")

# ===================== CODE AVAILABILITY ==============================
section_heading(doc, "Code Availability")
para(doc,
     "Both projects run end to end from a single MATLAB command and regenerate every "
     "figure, table, and report from one configuration file — nothing in the results is "
     "typed by hand. Neither requires an add-on toolbox: the two Statistics Toolbox "
     "functions the analysis would otherwise need are implemented from scratch so the "
     "studies reproduce on a bare MATLAB install. Full source, figures, and engineering "
     "reports: github.com/willemjaron.",
     size=9.5, space_after=2)

doc.save(OUT)
print("Wrote", OUT)
