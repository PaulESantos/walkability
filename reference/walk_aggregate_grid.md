# Aggregate Walkability Metrics to a Spatial Grid

Aggregates node-level walkability metrics (reachable network length,
intersection morphology, POI accessibility, or composite walk score)
onto a regular square or hexagonal spatial grid for neighborhood-scale
comparison.

## Usage

``` r
walk_aggregate_grid(x, cellsize_m = 250, hex = TRUE)
```

## Arguments

- x:

  A `walk_network`, `walk_reach`, `walk_morphology`, `walk_access`, or
  `walk_score` object.

- cellsize_m:

  Numeric grid cell size in meters (default `250`).

- hex:

  Logical. If `TRUE` (default), generates hexagonal cells; if `FALSE`,
  generates square cells.

## Value

A `walk_grid` S3 object containing:

- grid:

  `sf` POLYGON collection of non-empty grid cells with aggregated
  metrics.

- cellsize_m:

  The cell size in meters.

- hex:

  Logical indicating hexagonal vs square grid.

- metric_col:

  Primary numeric metric column name for plotting.

## Examples

``` r
data(streets_cusco)
net <- walk_build_network(streets_cusco, verbose = FALSE)
gr <- walk_aggregate_grid(net, cellsize_m = 300, hex = TRUE)
print(gr)
#> 
#> ── Walkability Spatial Grid Summary ────────────────────────────────────────────
#> ✔ Geometry: Hexagonal (300 m)
#> ✔ Active Cells: 37
#> • Primary Metric: intersection_density_km2
#> • Mean Value: 142.52
```
