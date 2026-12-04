# walkability

> **Quantify, diagnose, and map 10-minute pedestrian reach across urban
> street networks at native CPU speed.**

`walkability` computes the **reachable walkable network length within a
10-minute walk** (~750 m at 4.5 km/h) for every junction in a city.
Designed for urban planners and researchers, it analyzes OpenStreetMap
street data or user-provided road networks with a multi-threaded
**Rust** kernel and exact partial-edge credits.

![Reachable walkable network length in Cusco rendered with viridis
colormap](reference/figures/cusco_reach.png)  
*Reachable network length in Cusco. Yellow highlights dense, highly
permeable pedestrian districts (Historic Center); dark purple marks
fragmented outskirts and steep hillsides.*

------------------------------------------------------------------------

## Quickstart

### Installation

Install the development version from GitHub:

``` r

# install.packages("pak")
pak::pak("PaulESantos/walkability")
```

#### Requirements for source installations

R 4.2 or greater is required.

A working Rust toolchain is required when installing `walkability` from
source. Install Rust from
[rust-lang.org/tools/install](https://rust-lang.org/tools/install/). The
additional requirements are:

- Cargo 1.80 or greater, the Rust package manager.
- Rustc 1.80 or greater, the Rust compiler.

On Windows, install the matching version of Rtools first. Then, from a
terminal in the package project directory, the most practical Rust
target for an R + Rtools source build is:

``` sh
rustup override set stable-x86_64-pc-windows-gnu
```

CRAN binary installations on Windows and macOS do not normally require a
Rust installation; this requirement applies when compiling the package
from source.

### Reproducible Example with Real Urban Data

`walkability` includes real, curated street network datasets from
OpenStreetMap for **Cusco**, **Lima**, and **Arequipa**:

``` r

library(walkability)
library(sf)

# 1. Load real street network from Cusco (Historic Center, UTM 19S)
data(streets_cusco)

# 2. Build graph network & compute pedestrian reach (Rust)
net   <- walk_build_network(streets_cusco, walk_speed_kmh = 4.5, verbose = FALSE)
reach <- walk_compute_reach(net, time_min = 10, verbose = FALSE)

# 3. View results
reach
```

``` text
── Walkability Reachable Network Length ────────────────────────────────────────
✔ Isochrone Budget: 10.0 minutes (~750 m at 4.5 km/h)
✔ Evaluated Nodes: 249
• Average Reach: 8.75 km
• Highest Reach: 17.39 km
• Lowest Reach: 0.75 km
• 5th-95th percentile: 3.1 - 15.5 km
```

``` r

# 4. Point-to-point pedestrian routing & circuity
orig <- st_coordinates(net$nodes[net$nodes$is_giant, ])[1, 1:2]
dest <- st_coordinates(net$nodes[net$nodes$is_giant, ])[50, 1:2]
path <- walk_shortest_path(net, from = orig, to = dest)
path

# 5. Isochrone polygon generation (concave hull)
iso  <- walk_isochrone(net, origin = orig, time_min = c(5, 10))
iso

# 6. Urban intersection density & morphology
dens <- walk_intersection_density(net)
dens
```

------------------------------------------------------------------------

## Key Capabilities

- **Curated Real-World Datasets**: Out-of-the-box model networks for
  `streets_cusco`, `streets_lima`, and `streets_arequipa`.
- **Non-destructive Topological Diagnosis**:
  [`walk_diagnose_network()`](https://paulesantos.github.io/walkability/reference/walk_diagnose_network.md)
  inspects user street files, flags isolated islands, and locates
  near-miss *undershoots* without mutating geometries.
- **Controlled Geometric Repair & 3D Slope Speed**:
  [`walk_build_network()`](https://paulesantos.github.io/walkability/reference/walk_build_network.md)
  splits shared interior OSM nodes, protects grade-separated
  bridges/tunnels during planarization, consolidates complex
  intersections (`consolidate_tolerance_m`), and supports directed
  uphill/downhill speeds
  (`speed_fun = c("constant", "tobler", "higgins")`).
- **Exact Partial-Edge Dijkstra in Rust**:
  [`walk_compute_reach()`](https://paulesantos.github.io/walkability/reference/walk_compute_reach.md)
  computes exact fractional contributions for boundary edges (preserving
  parallel edges and self-loops) across CPU cores with zero heap
  reallocations.
- **Pedestrian Point-to-Point Routing**:
  [`walk_shortest_path()`](https://paulesantos.github.io/walkability/reference/walk_shortest_path.md)
  extracts the exact shortest path geometry, travel time, and route
  circuity detour ratio.
- **Isochrone Polygons & Subgraphs**:
  [`walk_isochrone()`](https://paulesantos.github.io/walkability/reference/walk_isochrone.md)
  generates exact reachable network corridors, concave hull polygons,
  and mutually disjoint concentric rings.
- **Decay, 2SFCA Accessibility & Walk Score**:
  [`walk_compute_access()`](https://paulesantos.github.io/walkability/reference/walk_compute_access.md)
  evaluates cumulative opportunities, distance-decay (`"exponential"`,
  `"gaussian"`, `"linear"`, `"power"`), `k_nearest` travel times, and
  Two-Step Floating Catchment Area (`"2sfca"`), while
  [`walk_score()`](https://paulesantos.github.io/walkability/reference/walk_score.md)
  computes a composite `0-100` index.
- **Urban Morphology, Spatial Grids & Edge Effects**:
  [`walk_intersection_density()`](https://paulesantos.github.io/walkability/reference/walk_intersection_density.md),
  [`walk_aggregate_grid()`](https://paulesantos.github.io/walkability/reference/walk_aggregate_grid.md)
  (hexagonal/square grids), and
  [`walk_flag_edge_effect()`](https://paulesantos.github.io/walkability/reference/walk_flag_edge_effect.md)
  analyze intersection structure and boundary truncation.
- **Centrality & Intervention Scenarios**:
  [`walk_betweenness()`](https://paulesantos.github.io/walkability/reference/walk_betweenness.md),
  [`walk_scenario_betweenness()`](https://paulesantos.github.io/walkability/reference/walk_scenario_betweenness.md),
  [`walk_scenario_close()`](https://paulesantos.github.io/walkability/reference/walk_scenario_close.md),
  and
  [`walk_compare_scenarios()`](https://paulesantos.github.io/walkability/reference/walk_compare_scenarios.md)
  model structural bottlenecks and street closures.
- **OpenStreetMap Data Ingestion**:
  [`walk_download_osm()`](https://paulesantos.github.io/walkability/reference/walk_download_osm.md)
  and
  [`walk_download_pois()`](https://paulesantos.github.io/walkability/reference/walk_download_pois.md)
  automate street-network and amenity retrieval.
- **Interactive Web App & Interoperability**:
  [`walk_app()`](https://paulesantos.github.io/walkability/reference/walk_app.md)
  launches a bilingual Shiny + MapLibre GL (`mapgl`) dashboard, and
  [`as_sfnetwork()`](https://paulesantos.github.io/walkability/reference/as_sfnetwork.md)
  /
  [`as_tidygraph()`](https://paulesantos.github.io/walkability/reference/as_tidygraph.md)
  enable two-way workflows with `sfnetworks` and `tidygraph`.
- **Publication-Ready Maps**:
  [`walk_plot_reach()`](https://paulesantos.github.io/walkability/reference/walk_plot_reach.md)
  renders clean `ggplot2` visualizations with 2nd–98th percentile
  scaling and ascending layer stacking.

------------------------------------------------------------------------

## Data Sources and Attribution

The bundled Cusco, Lima, and Arequipa street networks are derived from
[OpenStreetMap](https://www.openstreetmap.org/copyright) data and are
available under the [Open Database License
(ODbL)](https://opendatacommons.org/licenses/odbl/). When using,
redistributing, or adapting these datasets, retain the attribution **©
OpenStreetMap contributors** and comply with the ODbL.

You may also analyze a custom street network supplied as an `sf` object
or uploaded through the application. You are responsible for confirming
that you have the right to use and redistribute any user-provided data.

------------------------------------------------------------------------

## Scope & Limitations

- **Modeled speed**: Defaults to a design walking speed of 4.5 km/h
  (1.25 m/s) on planar networks, with optional Tobler/Higgins
  slope-directed speeds when a DEM (`elevation`) or 3D `Z` geometry is
  supplied.
- **Footway availability**: Walkable road classes exclude motorways,
  trunks, and segments tagged `foot = "no"` or `access = "private"`;
  dedicated sidewalk networks can be queried via
  `network_type = "sidewalk"`.
- **Grade separation**: Planarization respects `bridge`, `tunnel`, and
  `layer` tags when present in the input data.

*Read the complete [Methodology and Model
Assumptions](https://paulesantos.github.io/walkability/articles/metodologia-y-supuestos.html)
guide for details.*

------------------------------------------------------------------------

## Documentation & Vignettes

- **[Getting Started with walkability
  (English)](https://paulesantos.github.io/walkability/articles/getting-started.html)**:
  End-to-end English guide covering topological diagnostics, 3D slope
  speeds, reach, clipped isochrones, decayed POI accessibility,
  [`walk_score()`](https://paulesantos.github.io/walkability/reference/walk_score.md),
  hexagonal grids, and Rust edge betweenness.
- **[Guía de Inicio Rápido
  (Español)](https://paulesantos.github.io/walkability/articles/walkability-guide.html)**:
  Complete step-by-step workflow in Spanish with user-provided datasets,
  network repair, and diagnostic plots.
- **[Análisis Avanzado: Ruteo, Isócronas, Accesibilidad y
  Escenarios](https://paulesantos.github.io/walkability/articles/analisis-avanzado.html)**:
  Routing, concentric isochrones, decayed POI accessibility, composite
  [`walk_score()`](https://paulesantos.github.io/walkability/reference/walk_score.md),
  hexagonal grids, and closure scenarios.
- **[Visualización Cartográfica Avanzada con ggplot2 y
  patchwork](https://paulesantos.github.io/walkability/articles/visualizacion-avanzada.html)**:
  Composable `ggplot2` themes, custom vector layers, and multi-panel
  `patchwork` layouts.
- **[Metodología, Algoritmo Dijkstra en Rust y
  Supuestos](https://paulesantos.github.io/walkability/articles/metodologia-y-supuestos.html)**:
  Mathematical derivation of the partial-edge rule, CSR representations,
  and modeling assumptions.
- **[Resultados de Referencia en
  Ciudades](https://paulesantos.github.io/walkability/articles/ciudades-referencia.html)**:
  Benchmark findings and verified network statistics for Cusco,
  Arequipa, and Lima.

------------------------------------------------------------------------

## Citation & License

To cite `walkability` in publications, run `citation("walkability")`.
The current software citation is:

``` text
Santos Andrade, P. E. (2026). walkability: Urban Walkability and Active Transit
Network Analysis. R package version 0.2.0.
https://github.com/PaulESantos/walkability
```

Distributed under the [MIT
License](https://paulesantos.github.io/walkability/LICENSE).
