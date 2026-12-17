# OceanSpace

### An undergraduate MATLAB project for sustainable offshore solar site selection

OceanSpace applies **linear algebra, multivariable calculus and numerical optimisation** to a simple, interactive floating-solar planning problem. It assesses environmental constraints, compares connected deployment footprints, selects the best feasible candidate found and animates deployment on one ocean map.

**All environmental values, island shapes, protected regions and capacity limits are deterministic illustrative engineering assumptions. They are not random values, measured observations or real geography.** The application runs offline without APIs, accounts, downloads or additional toolboxes.

![Completed nominal simulation and selected deployment footprint](assets/screenshots/overview.png)

*Pacific Ocean · Island C · July · 500 MWp. These screenshots are captures of the running MATLAB application, not mock-ups.*

## Contents

- [Run the application](#run-the-application)
- [Controls and simulation stages](#controls-and-simulation-stages)
- [Project structure](#project-structure)
- [Nominal data and geometry](#nominal-data-and-geometry)
- [Engineering and environmental constraints](#engineering-and-environmental-constraints)
- [Mathematical model](#mathematical-model)
- [Connected-site optimisation](#connected-site-optimisation)
- [Verified examples](#verified-examples)
- [Replacing the environmental matrices](#replacing-the-environmental-matrices)
- [Testing and calculation audit](#testing-and-calculation-audit)
- [Scope and limitations](#scope-and-limitations)

## Run the application

Tested with **MATLAB R2024b on Windows**, using base MATLAB. Open this project folder as MATLAB's Current Folder and run:

```matlab
OceanSpace
```

1. Choose an ocean or sea, island A–E, installed capacity and assessment month.
2. Click **START SIMULATION** to execute all eight stages.
3. Use **PAUSE / RESUME** to inspect a stage, or **RESET** to cancel and clear it.
4. After completion, use **INSPECT SITE**, **FIT WORLD** or the **Map** dropdown.

**MWp** means installed peak capacity at standard test conditions, not continuous delivered power. **MWh** and **GWh** measure energy: 1 GWh = 1,000 MWh = 1,000,000 kWh.

## Controls and simulation stages

| Control | Behaviour |
|---|---|
| Ocean / sea | Selects one of seven nominal regional profiles |
| Target island | Selects A–E and the corresponding assumed connection limit |
| Installed PV (MWp) | Accepts positive finite real capacity within island and available-area limits |
| Assessment month | Selects January–December and the assumed seasonal conditions |
| START SIMULATION | Validates input, locks the inputs and starts the animation |
| PAUSE / RESUME | Freezes/continues the animation and optimiser checkpoints |
| RESET | Stops the timer, invalidates the current run and clears the map and result |
| FIT WORLD | Restores the complete 100 × 100 km domain |
| INSPECT SITE | Zooms to the selected footprint after a feasible result |
| Map dropdown | Shows assessment, solar, waves, depth, ecology, cyclone exposure or pollution without changing the calculated result |

Changing inputs clears a previous result so it cannot be mistaken for a result for the new settings.

The eight stages share one simulation screen:

1. Initialise the ocean and five islands.
2. Display the six environmental fields in turn.
3. Identify protected ecological regions.
4. Identify engineering exclusions.
5. Calculate weighted suitability.
6. Compare feasible connected footprints.
7. Highlight and label the selected deployment region.
8. Animate floating solar panels over that footprint.

![Paused simulation retaining the intermediate map](assets/screenshots/paused-screening.png)

*Pause/resume retains the calculation state. An infeasible run stops before inventing a deployment.*

Map colours are **red: ecological protection**, **amber: engineering exclusions**, **blue/teal: available ocean**, and **bright green: selected deployment footprint**. The dotted contour is the target island's connection window. Available ocean outside that window is ineligible for that target.

The result panel reports location in planning-grid kilometres, suitability, installed capacity, estimated annual energy, deployment area, model constraint status and the number of compared footprints. “Constraints passed” applies to this academic model, not to real environmental or construction permission.

## Project structure

Five application files keep data construction separate from assessment and optimisation:

| File | Responsibility |
|---|---|
| [OceanSpace.m](OceanSpace.m) | Native GUI, input validation, timer, pause/reset and results |
| [generateOcean.m](generateOcean.m) | Configuration, seven nominal profiles, island geometry and replaceable environmental matrices |
| [calculateSuitability.m](calculateSuitability.m) | Benefits, weighted suitability, hard exclusions, gradients and resource integration |
| [optimiseSite.m](optimiseSite.m) | Four-neighbour components, connected footprint search, fractional occupancy and energy integration |
| [animateOcean.m](animateOcean.m) | Map classifications, candidate markers and deployment animation |
| [testOceanSpace.m](testOceanSpace.m) | Separate numerical and GUI regression tests |
| `assets/screenshots/` | Application captures included in this README |

The application never reads the ignored `archive/` or `outputs/` folders. Earlier historical datasets and documents remain archived; external acquisition and recovery code is removed from the active project. PCA, SVD and eigenvalue decomposition are not used.

## Nominal data and geometry

All assumptions are available through one configuration structure:

```matlab
cfg = generateOcean('config');
disp(cfg.nominal)
```

### Seven regional profiles

These are **base coefficients before spatial and seasonal variations**, not measured regional averages. The depth coefficient is an assumed shelf slope, not an average ocean depth.

| Region | Solar, kWh/m²/day | Waves, m | Cyclone index | Depth slope, m/km | Ecology index | Pollution index | Solar amplitude |
|---|---:|---:|---:|---:|---:|---:|---:|
| Pacific Ocean | 5.2 | 1.6 | 0.35 | 3.0 | 0.48 | 0.20 | 0.18 |
| Atlantic Ocean | 4.4 | 1.9 | 0.32 | 3.8 | 0.43 | 0.28 | 0.28 |
| Indian Ocean | 5.7 | 1.5 | 0.45 | 2.8 | 0.55 | 0.30 | 0.22 |
| Southern Ocean | 3.2 | 2.8 | 0.55 | 7.0 | 0.38 | 0.10 | 0.55 |
| Arctic Ocean | 2.5 | 1.4 | 0.18 | 3.2 | 0.62 | 0.12 | 0.85 |
| Mediterranean Sea | 5.0 | 1.1 | 0.12 | 4.2 | 0.52 | 0.38 | 0.32 |
| Caribbean Sea | 5.6 | 1.3 | 0.52 | 2.0 | 0.65 | 0.25 | 0.12 |

The generated spatial matrices describe solar irradiation, wave height, cyclone risk, water depth, ecological sensitivity and pollution. Explicit sine/cosine and localised terms create repeatable spatial variation without randomness. The three indices are in [0,1]; they are not calibrated probabilities or pollutant concentrations.

- Domain: **100 × 100 km**; spacing: **0.4 km**; grid: **250 × 250 cells**.
- Each cell covers **0.16 km²**.
- The same five fictional island shapes are used across the seven profiles for comparison on common geometry.
- Fourier terms describe island outlines. Scaling, rotation, optional reflection and translation place them in the domain using affine matrices.
- Land is excluded. Island distances are minimum Euclidean distances to polygon segments, evaluated at cell centres.
- The protected mask combines sensitive habitat with a designated elliptical sanctuary. A replacement protection mask can replace that sanctuary.

![Solar field available independently after simulation](assets/screenshots/solar-layer.png)

*The Map selector exposes each environmental field after the animation. Field colours show relative spatial variation; result-panel readings refer to the selected footprint.*

### Seasonal normalisation

For seasonal amplitude `a`, month `m`, peak month `phi` and month length `d(m)`:

```text
raw(m) = 1 + a*cos(2*pi*(m-phi)/12)
f(m)   = 365*raw(m) / sum(d .* raw)
I(j,m) = annualDailyIrradiance(j)*f(m)
```

Thus `sum(d .* f) = 365`: the annual resource is preserved while sunlight is redistributed across months. The assumed peak is July except for the Southern Ocean, where it is January. A **365-day nominal year** is used; this is not a historical calendar dataset.

## Engineering and environmental constraints

Hard exclusions apply **before ranking**. Higher solar resource cannot compensate for protection or an engineering violation.

| Quantity | Allowed condition | Boundary behaviour |
|---|---|---|
| Land/water | Water cell | Land is always excluded |
| Protected zone | Protection mask is false | Marked cells are excluded |
| Ecology index `e` | `e < 0.82` | Exactly 0.82 is protected; assessment enforces this independently of the supplied protection mask |
| Depth `z` | `10 <= z <= 120` m | Both endpoints are allowed |
| Wave height `h` | `0 <= h <= 2.5` m | Exactly 2.5 m is allowed |
| Cyclone index `c` | `0 <= c <= 0.70` | Exactly 0.70 is allowed |
| Coast clearance | At least 1.5 km from every island coast | Exactly 1.5 km is allowed |
| Target connection | At most 25 km from the selected island coast | Exactly 25 km is allowed |
| Data availability | Six current fields and twelve solar months are finite | Missing values are excluded, not replaced with zero |
| Index validity | Cyclone, ecology and pollution in [0,1] | Invalid replacement indices are rejected; invalid direct assessment values are excluded |
| Requested capacity | Positive, real, finite and within island limit | Zero, negatives, NaN, Inf and complex values are rejected |
| Available area | One connected component accommodates the footprint | Disconnected patches cannot be added together to meet the request |

Assumed island limits: **A 1500, B 1000, C 2500, D 800 and E 1800 MWp**. Equality with a capacity limit is permitted when sufficient eligible connected area exists.

Clearance and connection limits use **cell centres**. The reported coast distance is from the footprint centroid to the target coast; it is a summary, not a replacement for per-cell eligibility checks. No engineered cable route is calculated.

![Input above the selected island limit is rejected](assets/screenshots/capacity-validation.png)

*For Island C, 3000 MWp exceeds the assumed 2500 MWp limit. Validation clears the previous result and prevents deployment. Separately, capacity within the island limit can still be infeasible if no sufficiently large suitable connected component exists.*

## Mathematical model

### Linear algebra: matrix normalisation and weighted suitability

Let `clip(x) = min(1,max(0,x))`. For each water cell:

| Benefit | Equation | Interpretation |
|---|---|---|
| Solar | `BG = clip(I/7)` | Higher resource; benefit saturates at 7 kWh/m²/day |
| Waves | `BW = 1-clip(h/2.5)` | Lower waves preferred |
| Cyclone risk | `BC = 1-c` | Lower assumed risk preferred |
| Depth | `BD = clip(1-abs(z-45)/75)` | Assumed preference for 45 m mooring depth |
| Ecology | `BE = 1-e` | Lower sensitivity preferred |
| Pollution | `BP = 1-p` | Lower pollution index preferred |

```text
S = 0.30*BG + 0.15*BW + 0.20*BC + 0.10*BD + 0.20*BE + 0.05*BP
```

Weights must be finite, nonnegative and sum to one. Valid scores are in [0,1]; the GUI displays `100*S`. Logical masks impose exclusions independently of these preferences. The 45 m depth preference and 7 kWh/m²/day solar reference are explicit assumptions.

**Hand check:** `I=5, h=1, c=0.2, z=45, e=0.2, p=0.1` gives **S = 0.769285714**, or **76.93/100**. The test suite checks this independently of the nominal generator.

### Multivariable calculus: spatial gradients

Central differences approximate interior derivatives:

```text
dF/dx ≈ [F(x+dx,y)-F(x-dx,y)] / (2*dx)
dF/dy ≈ [F(x,y+dy)-F(x,y-dy)] / (2*dy)
|grad F| = sqrt((dF/dx)^2 + (dF/dy)^2)
```

One-sided differences are used at finite boundaries; missing observations are not bridged. Irradiance and suitability gradients remain calculation outputs, not extra hidden optimisation weights. The analytic test field `F=2*x+3*y` must give gradient magnitude `sqrt(13)`.

### Numerical double integration: area and resource

A rectangular cell sum approximates a double integral. If `o(j)` is a selected cell's occupied fraction:

```text
cellArea = dx*dy
areaKm2  = sum(o)*cellArea
```

The incident resource over the assessed water is `sum(I(assessedMask))*cellArea`, in **GWh/day** when irradiation is in kWh/m²/day and cell area is in km². This diagnostic is incoming solar energy across assessed water, not electrical output or available deployment area.

Island polygon areas and centroids use the shoelace/Green's-theorem formulas. They describe island geometry; deployment area is integrated separately over occupied grid cells.

### Capacity and electrical energy

Default efficiency `eta=0.20`, gross-area factor `F=1.60` and performance ratio `PR=0.80` give:

```text
cellMWp      = 1000*eta*cellArea/F
requiredArea = requestedMWp*F/(1000*eta)
capacity(j)  = cellMWp*o(j)
E_month(m)   = PR*days(m)*sum(capacity(j)*I(j,m)/G_STC)
E_annual     = sum(E_month)
```

Here `G_STC = 1 kW/m²`. The factor 1000 converts standard irradiance over a km² into MW. Gross area includes assumed spacing beyond active module area. Daily irradiation divided by standard irradiance gives equivalent peak-sun hours per day; MWp times hours gives MWh.

**Module efficiency is already included in installed capacity; it is not multiplied into energy again.** Neither the gross-area factor nor performance ratio is applied twice.

## Connected-site optimisation

1. Score water cells and combine protection, engineering, data and target-connection masks.
2. Visit every eligible cell in a four-neighbour search to identify connected components. Diagonal contact alone is insufficient.
3. Calculate component area and capacity. Reject components smaller than the required footprint.
4. Start connected growth from distributed local score peaks and high-scoring spatial tile seeds in every viable component.
5. Expand through eligible frontier cells until the requested cell count is reached; deduplicate repeated footprints.
6. Assign fractional occupancy to the lowest-scoring selected cell when necessary, meeting the exact requested capacity.
7. Rank complete footprints by `sum(o.*S)/sum(o)`. Shorter occupancy-weighted target-coast distance breaks score ties.
8. Return the highest-ranked compared footprint, or report infeasibility.

A relaxed upper bound takes the highest eligible scores while ignoring connectivity. Reaching it can certify the score. Otherwise this multi-start method is a **heuristic**: “optimal” in the map means **best candidate found**, not an unconditional global optimum. Candidate count is neither component count nor enumeration of every possible connected subset.

## Verified examples

At the default 0.16 km² cell size, a full cell supports **20 MWp**.

| Capacity | Gross area | Cell equivalents | Occupancy |
|---:|---:|---:|---|
| 20 MWp | 0.160 km² | 1 | One full cell |
| 21 MWp | 0.168 km² | 1.05 | One full cell plus 5% of an adjacent selected cell |
| 110 MWp | 0.880 km² | 5.5 | Five full cells plus one half cell |
| 500 MWp | 4.000 km² | 25 | Twenty-five full cells |

For constant irradiation of 5 kWh/m²/day, a 110 MWp footprint produces:

```text
110*5*0.80*365 = 160600 MWh/year = 160.6 GWh/year
```

The screenshot's **Pacific / Island C / July / 500 MWp** run was checked in MATLAB:

| Output | Verified value |
|---|---:|
| Installed capacity | 500 MWp |
| Deployment area | 4.000 km² |
| Annual electrical energy | 773.905718 GWh |
| Suitability | 72.676422 / 100 |
| Compared footprints | 26 |
| Selected component's available area | 3076.8 km² |
| Centroid-to-target-coast distance | 23.561028 km |
| Relaxed upper-bound score gap | About 0.000001497 |
| Global certificate | Not attained; best compared candidate |

The annual total integrates **all twelve months**, not July's daily reading multiplied by 365. Rounded GUI values cannot reproduce the calculation to full numerical precision.

## Replacing the environmental matrices

The mathematical pipeline depends on names, units and grid geometry, not on a nominal versus measured data source. There is no elaborate importer.

| Field | Shape | Units / valid input |
|---|---|---|
| `irradiance` | `ny × nx × 12` | Monthly mean daily irradiation, kWh/m²/day; nonnegative or NaN |
| `wave` | `ny × nx` | Wave height, m; nonnegative or NaN |
| `storm` | `ny × nx` | Cyclone-risk index in [0,1] or NaN; not wind speed |
| `depth` | `ny × nx` | Depth positive down, m; nonnegative or NaN |
| `ecology` | `ny × nx` | Sensitivity index in [0,1] or NaN |
| `pollution` | `ny × nx` | Pollution index in [0,1] or NaN |
| `protected` (optional) | `ny × nx` | Logical or binary 0/1 mask |

All matrices must share the grid. With no optional protection mask, the nominal sanctuary remains an explicit planning assumption. Supplying one replaces the sanctuary; sensitivity at or above the ecological threshold is still protected independently. Physical concentrations or wind speeds cannot simply be renamed as indices without a justified mapping.

```matlab
cfg = generateOcean('config');
% Your future MAT file contains the fields described above:
data = load('my_environment.mat');
w = generateOcean(1,7,cfg,data);
a = calculateSuitability(w,3,cfg);
s = optimiseSite(w,a,3,500,cfg);
result = optimiseSite('simulate',w,a,s,cfg);
```

This example requires your own compatible MAT file; none is fabricated as observations. A future CSV reader only needs to construct this structure. Real geography would also require a compatible coordinate grid, projection and island boundaries. The shipped GUI remains labelled as a nominal academic simulation.

## Testing and calculation audit

```matlab
testOceanSpace          % numerical tests and actual GUI callbacks
testOceanSpace(false)   % numerical tests alone; used by CI
```

The calculation/constraint review was executed in MATLAB R2024b on 17 December 2026:

| Check | Coverage / outcome |
|---|---|
| Regional capacities | Seven profiles × five islands × 100, 400, 500 MWp: **105 scenarios passed** |
| Determinism | Repeat generation returns identical matrices |
| Suitability | Bounded nominal scores and independent weighted hand calculation |
| Threshold boundaries | Exact allowed depth, wave, cyclone, coast and connection values, and values just outside each limit |
| Ecological protection | Protection mask and sensitivity threshold independently exclude cells |
| Unknown or invalid inputs | Missing environmental values, a missing solar month, invalid indices and invalid capacity cannot produce eligible deployments |
| Connected ranking | Independent small-grid enumeration, disconnected patches, undersized high-score component and viable alternative |
| Capacity and area | Exact fractional capacities including 0.1, 20, 21 and 110 MWp; correct gross area |
| Electrical energy | Constant-resource hand check and independent twelve-month totals |
| Calculus | Analytic gradient test and numerical resource integral |
| Replacement data | Supplied matrices run through the same assessment and optimisation functions |
| GUI | Seven regions, five islands, twelve months, eight stages, map views, input validation, zoom, pause/resume and reset passed |
| MATLAB Code Analyzer | **Zero findings** |

Two guard improvements came from this review: assessment now enforces the ecology threshold independently, and replacement risk/sensitivity inputs above 1 are rejected. Optional protection masks must be logical/binary. These changes retain the approved GUI and simulation stages.

Logs and temporary screenshot-capture code remain under ignored `outputs/`. Screenshots are intentionally included under `assets/screenshots/` so relative image links render on GitHub. The application remains five source files plus one test file.

## Scope and limitations

- This is a teaching and screening model, not a surveyed site, real-data forecast or environmental impact assessment.
- Geometry, weights, thresholds, seasonal patterns and island limits are declared assumptions. Changing them changes the result.
- Environmental constraints describe the chosen assessment month. Annual solar yield does not prove year-round engineering suitability.
- Distances use cell centres. Subcell boundary overlap, exact fractional module layout, mooring lines and engineered cable routes are not resolved.
- Wave dynamics, sea ice, design return periods, detailed electrical losses and economic optimisation are absent. A fixed performance ratio represents aggregate losses.
- Estimated annual energy is not guaranteed continuous output. No construction or regulatory approval is implied.
- The connected multi-start search is not exhaustive. A global score claim requires attaining its independent bound.

No existing simulation control or animation stage was removed in this review. The application runs offline. Running the application or tests never commits or publishes changes.
