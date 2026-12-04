# PBPK Layout Guidance

Detailed layout recipes for PBPK models, including whole-body circulation
layouts and ACAT GI absorption chains. Load this reference when building
or modifying PBPK models with diagram layouts.

---

## Recipe F: PBPK Model (Circulation-Based Layout)

PBPK models have a distinctive physiological structure: blood circulates
through a closed loop of organ compartments, drug is absorbed from the
GI tract, distributed to organs, metabolized, and eliminated. The layout
uses a **left-to-right column orientation** following the drug's path
through the body.

### Structural subsystems in a PBPK model

| Subsystem            | Typical compartments                     | Role                      |
|----------------------|------------------------------------------|---------------------------|
| **Blood vessels**    | Venous, Arterial                         | Circulation boundaries    |
| **Pulmonary**        | Lung                                     | Venous -> Arterial bridge |
| **Hepatic / portal** | Liver, Portal Vein, Spleen               | First-pass metabolism     |
| **GI / ACAT**        | Stomach, Duodenum, Jejunum, Ileum, Colon | Drug absorption           |
| **Peripheral organs**| Heart, Brain, Muscle, Kidney, Skin, etc. | Tissue distribution       |
| **Elimination**      | Urine/Bladder, Bile                      | Drug removal              |
| **Observables**      | Calculations, Plasma, Dose               | Derived quantities        |

### Column Layout (left to right)

```
Col 1         Col 2        Col 3     Col 4      Col 5      Col 6
ACAT        -> PV/Spleen -> Liver  -> |Venous|   Organs    |Arterial|
(stacked)                             | bar  |  (stacked)  |  bar   |
                                      |      |             |        |
                                           [Lung] (top, bridging bars)
```

| Column | Contents            | x offset | Width   | Notes                         |
|--------|---------------------|----------|---------|-------------------------------|
| 1      | ACAT segments       | 20       | 360     | Vertical stack, 50 px gaps    |
| 2      | PortalVein, Spleen  | +100 gap | 130     | Stacked vertically            |
| 3      | Liver               | +100 gap | 120     | Single compartment            |
| 4      | Venous              | +100 gap | 70      | **Tall vertical bar**         |
| 5      | Peripheral organs   | +100 gap | 160     | Vertical stack, 60 px gaps    |
| 6      | Arterial            | +100 gap | 70      | **Tall vertical bar**         |
| top    | Lung                | centered | 120     | Bridges Venous <-> Arterial   |

> **Critical rule: Organs sit BETWEEN the blood vessel bars.** Venous
> is on the left of the organ stack, Arterial on the right. This
> ensures Organ->Venous outflow lines go left (short) and Arterial->Organ
> inflow lines come from the right (short). Placing organs outside the
> bars forces return lines to cross through a blood vessel — always wrong.

### Blood vessel bars

Venous and Arterial are drawn as **tall narrow vertical bars** (`70 px
wide`) that span the full height of the organ stack. This makes them
visually distinct as circulation boundaries and provides a clear bus
that all organ connections attach to.

- Bar height = organ stack total height (n organs x 100 + (n-1) x 60)
- Bar top y = first organ top y
- Species block centered vertically within the bar, `50 x 16`

### Organ stack

Peripheral organs are stacked vertically **between** the blood vessel
bars. Each organ is `160 x 100` with a single centered Drug species
(`50 x 16`). Stack with `60 px` vertical gaps.

- Organ->Venous reaction: in the gap between organ left edge and Venous
  right edge, y-aligned with the organ species
- Arterial->Organ reaction: in the gap between Arterial left edge and
  organ right edge, y-aligned with the organ species
- Stagger inflow/outflow reaction y by +/-12 px to prevent line crossings

### Hepatic sub-loop

Liver, PortalVein, and Spleen form a compact group in columns 2-3:

- PortalVein and Spleen stack vertically in column 2
- Liver sits in column 3, horizontally aligned with PortalVein
- PV->Liver reaction in the gap between them
- Liver->Venous reaction in the gap between Liver and Venous bar
- Arterial->Liver reaction in the same gap, vertically offset
- Liver is NOT a peripheral organ — never place it in the organ stack

### Lung

Lung sits at the top of the diagram, horizontally centered between the
Venous and Arterial bars. It bridges the circulation loop:
Venous -> Lung -> Arterial. Place reaction nodes between Lung and their
respective bars.

### ACAT GI chain

ACAT segments stack vertically in column 1. Each segment contains
Drug_unreleased and Drug_dissolved **side by side horizontally** (not
stacked vertically). Absorption reactions go right from dissolved
species into PortalVein. See Recipe G below for full details.

### PBPK color assignments

| Subsystem           | Color        | Compartments                      |
|---------------------|--------------|-----------------------------------|
| Blood / Circulation | Light purple | Venous, Arterial, Lung            |
| Peripheral organs   | Light blue   | Heart, Brain, Muscle, Kidney, etc.|
| Hepatic sub-loop    | Light green  | Liver, PortalVein, Spleen         |
| GI / ACAT chain     | Light orange | Stomach, Duodenum, Jejunum, etc.  |

---

## Recipe G: ACAT GI Absorption Chain (Detailed)

This recipe provides **concrete sizing and positioning rules** for
ACAT GI absorption segments.

### Why side-by-side species (not vertical stacking)

ACAT segments connect sequentially: each segment's Drug_unreleased
and Drug_dissolved transit to the next segment's corresponding species.
If species are stacked vertically, the inter-segment transit lines
**must cross the other species** in the compartment — this is
unavoidable and creates line-through-block violations in every gap.

Placing species **side by side horizontally** gives each species its
own vertical column. Transit lines stay within their column and never
cross the other species.

```
WRONG (vertical stacking):        CORRECT (side by side):

+-----------------+                +-------------------------------+
| Drug_unreleased |                | Drug_unreleased Drug_dissolved |
| Drug_dissolved  |                +-------------------------------+
+-----------------+                       |              |
       | X lines cross                    |              |
+-----------------+                +-------------------------------+
| Drug_unreleased |                | Drug_unreleased Drug_dissolved |
| Drug_dissolved  |                +-------------------------------+
+-----------------+
```

### Compartment sizing

| Property          | Value     | Notes                                    |
|-------------------|-----------|------------------------------------------|
| Width             | `360`     | Two 130 px species, 20 px margins, 60 px gap |
| Height            | `80`      | Single row of species                    |
| Vertical gap      | `50`      | Between adjacent segments                |
| Species width     | `130`    | Both names are 14-15 chars (>= 13 rule)  |
| Species height    | `16`     | Standard                                 |

### Species placement within each segment

```
+---------------------------------------------------+
| <-20px-> [Drug_unreleased 130x16] <-60px-> [Drug_dissolved 130x16] <-20px-> |
|        x=comp_x+20                       x=comp_x+210                       |
|        y=comp_y+comp_h/2-8               y=comp_y+comp_h/2-8                |
+---------------------------------------------------+
          comp_w = 360, comp_h = 80
```

Both species share the same y-coordinate (vertically centered in the
compartment). The 60 px horizontal gap between them leaves room for the
dissolution reaction node. The 20 px margins match the default `Padding`
of `addAndPositionCompartment`; smaller margins get auto-fixed. Pass
`AutoExpand=false`: it assumes vertically stacked species and would grow
the height to 92.

### Reaction placement

| Reaction type          | Position                                          |
|------------------------|---------------------------------------------------|
| **Dissolution** (intra-comp) | Between the two species: `x=comp_x+173, y=comp_y+33` |
| **Unreleased transit** (inter-comp) | In vertical gap, aligned with unreleased column: `x=unreleased_cx-7` |
| **Dissolved transit** (inter-comp) | In vertical gap, aligned with dissolved column: `x=dissolved_cx-7` |
| **Absorption** (dissolved->PV) | In horizontal gap between ACAT right edge and PV left edge, y-aligned with dissolved species |
| **Fecal elimination** (Colon->null) | Below Colon, one per column (unreleased column and dissolved column) |

> **Key rule:** Transit reaction nodes must be **x-aligned with their
> species column** so that connection lines run vertically and never
> cross the other species.

### Positioning formula (5 standard ACAT segments)

```matlab
acatX = 20;  acatW = 360;  acatH = 80;  acatGap = 50;
segNames = {'Stomach','Duodenum','Jejunum','Ileum','Colon'};

for i = 1:5
    y = 50 + (i-1)*(acatH + acatGap);  % segment top y

    % Compartment
    simbio.diagram.setBlock(comp, 'Position', [acatX y acatW acatH]);

    % Drug_unreleased: left side, 130x16
    simbio.diagram.setBlock(sp_unr, 'Position', [acatX+20, y+acatH/2-8, 130, 16]);

    % Drug_dissolved: right side, 130x16
    simbio.diagram.setBlock(sp_dis, 'Position', [acatX+210, y+acatH/2-8, 130, 16]);
end
```

### Complete ACAT example positions (for `acatX=20`)

| Segment   | Comp position      | Drug_unreleased    | Drug_dissolved     |
|-----------|--------------------|--------------------|---------------------|
| Stomach   | `[20 50 360 80]`   | `[40 82 130 16]`   | `[230 82 130 16]`   |
| Duodenum  | `[20 180 360 80]`  | `[40 212 130 16]`  | `[230 212 130 16]`  |
| Jejunum   | `[20 310 360 80]`  | `[40 342 130 16]`  | `[230 342 130 16]`  |
| Ileum     | `[20 440 360 80]`  | `[40 472 130 16]`  | `[230 472 130 16]`  |
| Colon     | `[20 570 360 80]`  | `[40 602 130 16]`  | `[230 602 130 16]`  |

### Two-species compartments (side-by-side arrangement)

For compartments in sequential chains where both species transit:

- Compartment size: `360 x 80`
- Species width: `130 x 16` (both names typically 13+ chars)
- Drug_unreleased: `[comp_x+20, comp_y+comp_h/2-8, 130, 16]` (left)
- Drug_dissolved: `[comp_x+210, comp_y+comp_h/2-8, 130, 16]` (right)
- Dissolution reaction node between them: `[comp_x+173, comp_y+33, 15, 15]`
- Transit reactions in vertical gaps must be **x-aligned with their
  species column** to prevent line crossings


---

## Recipe H: Tissue Sub-Compartment PBPK (ADC / mAb Models)

Whole-body PBPK models for antibody-drug conjugates (ADCs) and monoclonal
antibodies (mAbs) subdivide each tissue into **Vascular**, **Endosomal**,
and **Interstitial** sub-compartments. This recipe provides concrete
sizing, spacing, and color rules for the resulting high-block-count
diagrams (typically 40+ compartments, 150+ species, 400+ reactions).

### Structural overview

| Sub-compartment | Role | Typical species |
|-----------------|------|-----------------|
| **Vascular** (`_Vas`) | Blood flow, extravasation | ADC, Ab, Payload |
| **Endosomal** (`_Endo`) | Pinocytosis, FcRn binding/recycling | ADC, Ab, FcRn, ADC_FcRn, Ab_FcRn, Payload |
| **Interstitial** (`_Int`) | Lymph drainage, target binding | ADC, Ab, Payload (+ TMDD species in Tumor) |

Central pools:
- **Plasma** — tall left bar (arterial/venous blood pool)
- **LymphNode** — tall right bar (lymphatic return)
- **Tumor_Cell** (optional) — intracellular payload for bystander effect

### Column layout (left to right)

```
Plasma | Vascular | Endosomal | Interstitial | LymphNode
(bar)    (column)   (column)    (column)       (bar)
```

| Column | Contents | x offset | Width | Notes |
|--------|----------|----------|-------|-------|
| 1 | Plasma | 20 | 150 | Tall vertical bar spanning all rows |
| 2 | Vascular | 260 | 340 | Single row: ADC, Ab, Payload |
| 3 | Endosomal | 680 | 520 | Two rows: free species + FcRn complexes |
| 4 | Interstitial | 1280 | 340 | Single row (except Tumor: two rows with TMDD) |
| 5 | LymphNode | 1700 | 150 | Tall vertical bar spanning all rows |

> **Key constraint:** Compartment `x + width` must not reach the next
> column's `x`. This is enforced by `setBlock` at position-set time and
> is the most common cause of layout failures. Always verify:
> `IX + IW < LX` (e.g., 1280 + 340 = 1620 < 1700).

### Row sizing

| Property | Recommended | Rationale |
|----------|-------------|-----------|
| Row height | **160 px** | Fits two species rows with 60 px vertical gap between them |
| Row gap | **100 px** | Room for inter-compartment reaction nodes (15×15) |
| Group gap | **60 px** | Visual separation between organ system groups |

> **90 px row height is too cramped** for endosomal compartments with
> two species rows. At 90 px, the second row sits only 22 px from the
> bottom edge, causing species to crowd the compartment border. Use
> 160 px minimum for any compartment with two species rows.

### Tissue ordering and organ-system grouping

Tissues are ordered top-to-bottom, grouped by organ system with an
extra gap (`GG`) between groups. Use `newGroup` flags to mark where
group breaks occur.

| Row | Tissue(s) | System | Color (RGB) | Group break before? |
|-----|-----------|--------|-------------|---------------------|
| 1 | Lung | Pulmonary | `[0.72 0.87 1.0]` sky blue | — |
| 2 | Heart | Cardiovascular | `[1.0 0.80 0.80]` light red | Yes |
| 3–5 | Gut, Spleen, Liver | Hepatic / portal | `[0.72 0.93 0.72]` light green | Yes (before Gut) |
| 6 | Kidney | Renal | `[1.0 1.0 0.72]` light yellow | Yes |
| 7–8 | Muscle, Bone | Musculoskeletal | `[0.85 0.75 1.0]` light purple | Yes (before Muscle) |
| 9–10 | Skin, Brain | Integumentary / neural | `[0.72 1.0 1.0]` light cyan | Yes (before Skin) |
| 11–12 | Adipose, Rest | Other | `[0.88 0.88 0.88]` light gray | Yes (before Adipose) |
| 13 | Tumor | Oncology | `[1.0 0.85 0.72]` light orange | Yes |

Central bars (Plasma, LymphNode): `[0.90 0.82 1.0]` light purple, `FontWeight = 'bold'`.

### Species placement per column type

Use the **equal-distribution formula** for all rows:

```
gap = (compartmentWidth - sum(speciesWidths)) / (numSpecies + 1)
```

This produces uniform left margin, inter-species gaps, and right margin
in one calculation.

**Vascular / Interstitial (single row, 3 species):**

```matlab
widths = [50, 50, 100];  % ADC, Ab, Payload
gap = (cw - sum(widths)) / 4;  % = (340 - 200) / 4 = 35
sx = cx + gap;
sy = cy + round((ch - 16) / 2);  % vertically centered
for s = 1:3
    simbio.diagram.setBlock(sp(s), 'Position', [round(sx), sy, widths(s), 16]);
    sx = sx + widths(s) + gap;
end
```

**Endosomal (two rows, 6 species):**

```matlab
% Vertical centering of two rows
rowGap = 60;
contentH = 16 + rowGap + 16;          % = 92
topMargin = round((ch - contentH)/2); % = (160-92)/2 = 34

% Row 1: ADC(50), Ab(50), FcRn(50)
r1w = [50, 50, 50];
gap1 = (cw - sum(r1w)) / 4;  % = (520-150)/4 = 92.5
sx = cx + gap1;  sy = cy + topMargin;
% ... equal-distribution loop

% Row 2: ADC_FcRn(100), Ab_FcRn(100), Payload(100)
r2w = [100, 100, 100];
gap2 = (cw - sum(r2w)) / 4;  % = (520-300)/4 = 55
sx = cx + gap2;  sy = cy + topMargin + 16 + rowGap;
% ... equal-distribution loop
```

**Tumor_Int (two rows):**

- Row 1: ADC(50), Ab(50), Payload(100) — standard species
- Row 2: Target(50), ADC_Target(100), Ab_Target(100) — TMDD species
- Same vertical centering as endosomal; each row equal-distributed
  independently

**Plasma / LymphNode (vertical stack):**

Species are stacked vertically near the top of the tall bar. Center
each species horizontally within the bar width; use 50 px vertical
gaps:

```matlab
startY = cy + 40;
for s = 1:3
    sx = cx + round((cw - widths(s)) / 2);
    sy = startY + (s-1) * (16 + 50);
    simbio.diagram.setBlock(sp(s), 'Position', [sx, sy, widths(s), 16]);
end
```

### Tumor_Cell placement

Place **below** the Tumor row, not to its right — placing it to the
right of Tumor_Int causes it to overlap with the LymphNode column.

```matlab
% Tumor_Cell: below Tumor row, aligned with Interstitial column
tcPos = [IX, tumorY + RH + 30, 200, 100];
% Payload centered inside
payloadPos = [IX + 50, tumorY + RH + 30 + 42, 100, 16];
```

### Reaction positioning

With 400+ reactions, `repositionAllReactions` exceeds the block-count
threshold. Use centroid-based positioning instead:

```matlab
for r = 1:numel(model.Reactions)
    rx = model.Reactions(r);
    parts = [rx.Reactants; rx.Products];
    if isempty(parts), continue; end
    sumX = 0; sumY = 0; n = 0;
    for p = 1:numel(parts)
        pos = simbio.diagram.getBlock(parts(p), 'Position');
        if iscell(pos), pos = pos{1}; end  % split (cloned) species
        sumX = sumX + pos(1) + pos(3)/2;
        sumY = sumY + pos(2) + pos(4)/2;
        n = n + 1;
    end
    cx = round(sumX/n) - 7;
    cy = round(sumY/n) - 7;
    simbio.diagram.setBlock(rx, 'Position', [cx, cy, 15, 15]);
end
```

### Build procedure for existing models

When rearranging an existing model to this layout, use the
**evacuation procedure** (`evacuation-procedure-guidance.md`):
park reactions → park compartments (species move with them) →
position compartments → position species → position reactions →
apply colors. Direct resize fails because `setBlock` enforces
no-overlap in real time.

---

----

Copyright 2026 The MathWorks, Inc.

----
