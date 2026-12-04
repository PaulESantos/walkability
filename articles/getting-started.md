# Getting Started with walkability

## Overview

**`walkability`** provides high-performance geospatial graph analysis
for urban street networks, pedestrian accessibility, and active
mobility. Its computational core is written in **Rust** (`extendr` +
`rayon`), combining Compressed Sparse Row (CSR) representations,
multi-threaded Dijkstra search with **exact partial-edge credits**,
slope-directed walking speeds (Tobler / Higgins), distance-decay & 2SFCA
accessibility, and parallel Brandes edge betweenness.

This guide walks through a complete end-to-end workflow using the
bundled **Historic Center of Cusco** street network (`streets_cusco`,
projected in UTM Zone 19S, `EPSG:32719`).

------------------------------------------------------------------------

## 1. Topological Health Diagnosis

Before mutating any geometry,
[`walk_diagnose_network()`](https://paulesantos.github.io/walkability/reference/walk_diagnose_network.md)
inspects component fragmentation, dead ends (*cul-de-sacs*), and
near-miss digitization gaps (*undershoots*) using spatial indexing:

``` r

library(walkability)
library(sf)
#> Linking to GEOS 3.14.1, GDAL 3.12.2, PROJ 9.7.1; sf_use_s2() is TRUE

data(streets_cusco)
diag <- walk_diagnose_network(streets_cusco, snap_search_radius_m = 5.0)
print(diag)
#> 
#> ── Walkability Network Health Diagnosis ────────────────────────────────────────
#> ✔ Total network analyzed: 484 segments (40.0 km)
#> ✔ Total components detected: 125
#> • Giant (main) component: 68.3% of network (27.3 km)
#> ! Detected 124 disconnected components / islands (12.69 km, 31.7% of network).
#> ℹ Identified 81 potential undershoots (dangling ends located <= 5 m from another street).
#> ! Recommendation: You can fix these by running walk_build_network(..., repair =
#>   TRUE, snap_tolerance_m =
#> 5
#> ).
#> 
#> Run `plot(diagnosis)` to inspect isolated segments and undershoots on a map.
```

------------------------------------------------------------------------

## 2. Building the Pedestrian Routing Network

[`walk_build_network()`](https://paulesantos.github.io/walkability/reference/walk_build_network.md)
converts `LINESTRING` / `MULTILINESTRING` streets into a clean
pedestrian routing graph. It splits shared interior OSM nodes
automatically, optionally snaps endpoint gaps and planarizes
ground-level crossings (while protecting `bridge`, `tunnel`, and `layer`
overpasses), and supports 3D DEM or `Z`-coordinate slope-dependent
speeds (`speed_fun = c("constant", "tobler", "higgins")`):

``` r

net <- walk_build_network(
  data = streets_cusco,
  walk_speed_kmh = 4.5,
  repair = TRUE,
  snap_tolerance_m = 5.0,
  planarize = TRUE,
  keep_components = "largest",
  verbose = FALSE
)
print(net)
#> 
#> ── Walkability Network ─────────────────────────────────────────────────────────
#> ✔ Total nodes: 598 (Giant component: 598)
#> ✔ Total edges: 822 segments (39.1 km)
#> ✔ Walking speed: 4.5 km/h (1.25 m/s)
#> ✔ Connected components: 1
#> ✔ CRS: EPSG:32719
```

------------------------------------------------------------------------

## 3. Reachable Walkable Network Length (10-Minute Walk)

[`walk_compute_reach()`](https://paulesantos.github.io/walkability/reference/walk_compute_reach.md)
evaluates the total physical length of streets reachable within a
walking time budget from every junction, crediting frontier edges for
their exact reachable fraction and preserving parallel street segments:

``` r

reach <- walk_compute_reach(net, time_min = 10.0, verbose = FALSE)
print(reach)
#> 
#> ── Walkability Reachable Network Length ────────────────────────────────────────
#> ✔ Isochrone Budget: 10.0 minutes (~750 m at 4.5 km/h)
#> ✔ Evaluated Nodes: 598
#> • Average Reach: 19.24 km
#> • Highest Reach: 28.66 km
#> • Lowest Reach: 0.75 km
#> • 5th-95th percentile: 7.0 - 28.0 km
plot(reach)
```

![](getting-started_files/figure-html/unnamed-chunk-4-1.png)

------------------------------------------------------------------------

## 4. Point-to-Point Routing & Clipped Isochrones

Compute optimal shortest paths with
[`walk_shortest_path()`](https://paulesantos.github.io/walkability/reference/walk_shortest_path.md)
and non-overlapping concentric isochrone rings (with exact fractional
linestring clipping on frontier edges) using
[`walk_isochrone()`](https://paulesantos.github.io/walkability/reference/walk_isochrone.md):

``` r

coords <- st_coordinates(net$nodes)
origin_xy <- coords[1, 1:2]
dest_xy   <- coords[50, 1:2]

route <- walk_shortest_path(net, from = origin_xy, to = dest_xy)
print(route)
#> 
#> ── Walkability Shortest Path ───────────────────────────────────────────────────
#> ✔ Origin Node: 0 -> Destination Node: 49
#> ✔ Nodes Visited: 28
#> • Walking Distance: 1117.3 m (1.12 km)
#> • Estimated Time: 14.9 min (894 s)
#> • Route Circuity: 1.212

iso <- walk_isochrone(net, origin = origin_xy, time_min = c(5, 10), rings = TRUE)
plot(iso)
```

![](getting-started_files/figure-html/unnamed-chunk-5-1.png)

------------------------------------------------------------------------

## 5. Amenity Accessibility, Composite Walk Score & Spatial Grids

Evaluate distance-decayed or Two-Step Floating Catchment Area
(`method = "2sfca"`) accessibility to Points of Interest
([`walk_compute_access()`](https://paulesantos.github.io/walkability/reference/walk_compute_access.md)),
synthesize a `0-100` composite walkability index
([`walk_score()`](https://paulesantos.github.io/walkability/reference/walk_score.md)),
and aggregate onto hexagonal neighborhoods
([`walk_aggregate_grid()`](https://paulesantos.github.io/walkability/reference/walk_aggregate_grid.md)):

``` r

sample_pois <- net$nodes[seq(1, min(100, nrow(net$nodes)), by = 20), ]
sample_pois$category <- rep(c("food", "health", "parks", "transit", "education"), length.out = nrow(sample_pois))

ws <- walk_score(
  network = net,
  pois = sample_pois,
  category_col = "category",
  time_min = 10.0,
  decay = "exponential",
  verbose = FALSE
)
print(ws)
#> 
#> ── Walkability Composite Score (0-100) ─────────────────────────────────────────
#> ✔ Budget: 10.0 min | Decay: exponential
#> ✔ Evaluated Junctions: 598
#> • Mean Score: 27.5 / 100
#> • Median (IQR): 29.3 (19.6 - 35.2)
#> • Range: 3.8 - 47.1

hex_grid <- walk_aggregate_grid(ws, cellsize_m = 250, hex = TRUE)
plot(hex_grid)
```

![](getting-started_files/figure-html/unnamed-chunk-6-1.png)

------------------------------------------------------------------------

## 6. Parallel Edge Betweenness & Street Closure Scenarios

Identify structural bottlenecks and evaluate pedestrianization detours
using the native multi-threaded Rust Brandes engine
([`walk_betweenness()`](https://paulesantos.github.io/walkability/reference/walk_betweenness.md)
and
[`walk_scenario_betweenness()`](https://paulesantos.github.io/walkability/reference/walk_scenario_betweenness.md)):

``` r

bw <- walk_betweenness(net, radius_m = 800)
print(bw)
#> 
#> ── Walkability: Edge Betweenness Centrality ────────────────────────────────────
#> ℹ Evaluated segments: 822 | Radius: 800 | Snap: 0m
#> ℹ Max betweenness: 11347 | Mean: 1835.2
#> 
#> ── Top Structural Bottlenecks: ──
#> 
#>  # ID          Name        Type Length (m) Betweenness Norm (0-100) Percentile
#>   369     (Unnamed)     footway       13.0       11347       100.00       100%
#>   745     Espaderos residential       48.0        9435        83.15      99.9%
#>   307       Espinar residential        2.8        9428        83.09      99.8%
#>   746     Espaderos residential        2.4        9323        82.16      99.6%
#>   430 Calle Triunfo residential      107.0        9179        80.89      99.5%
#>      Classification
#>  Critical (Top 10%)
#>  Critical (Top 10%)
#>  Critical (Top 10%)
#>  Critical (Top 10%)
#>  Critical (Top 10%)
#> ! Note: Measures structural shortest-path centrality, not observed traffic volume or congestion.
plot(bw)
```

![](getting-started_files/figure-html/unnamed-chunk-7-1.png)
