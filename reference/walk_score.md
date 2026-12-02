# Compute Composite Pedestrian Walkability Score (0-100)

Computes a composite Walk Score-style walkability index (0 to 100) for
every junction in a street network by combining distance-decayed
accessibility to urban amenities (POIs) with local street-network
connectivity (intersection density / node valence).

## Usage

``` r
walk_score(
  network,
  pois,
  category_col = NULL,
  category_weights = NULL,
  time_min = 15,
  decay = c("exponential", "gaussian", "linear", "power", "none"),
  decay_param = NULL,
  morphology_weight = 0.15,
  n_threads = 2L,
  verbose = TRUE
)
```

## Arguments

- network:

  A `walk_network` object produced by
  [`walk_build_network()`](https://paulesantos.github.io/walkability/reference/walk_build_network.md).

- pois:

  An `sf` points collection containing destination facilities/POIs.

- category_col:

  Optional column name in `pois` identifying amenity categories (e.g.,
  `"category"` or `"amenity"`).

- category_weights:

  Optional named numeric vector of category weights (e.g.,
  `c(food = 3, transit = 2, parks = 1)`). Categories not listed receive
  weight 1.

- time_min:

  Maximum walking budget in minutes (default `15.0`).

- decay:

  Distance/time-decay function passed to
  [`walk_compute_access()`](https://paulesantos.github.io/walkability/reference/walk_compute_access.md)
  (default `"exponential"`).

- decay_param:

  Optional numeric decay parameter (default `0.15` for exponential).

- morphology_weight:

  Weight in `[0, 1]` given to local intersection connectivity versus POI
  accessibility (default `0.15`).

- n_threads:

  Number of CPU threads to use in parallel (integer \>= 1, default
  `2L`).

- verbose:

  Logical. If `TRUE`, prints score summary.

## Value

A `walk_score` S3 object containing:

- nodes:

  `sf` points table augmented with `walk_score` (0-100), `poi_score`,
  and `connectivity_score`.

- edges:

  `sf` lines table augmented with `walk_score` (mean of endpoints).

- summary:

  Summary statistics (min, mean, median, max, p25, p75).

- network:

  The input `walk_network`.

## Examples

``` r
data(streets_cusco)
net <- walk_build_network(streets_cusco, verbose = FALSE)
sample_pois <- net$nodes[seq(1, min(100, nrow(net$nodes)), by = 20), ]
ws <- walk_score(net, pois = sample_pois, time_min = 5, verbose = FALSE)
print(ws)
#> 
#> ── Walkability Composite Score (0-100) ─────────────────────────────────────────
#> ✔ Budget: 5.0 min | Decay: exponential
#> ✔ Evaluated Junctions: 592
#> • Mean Score: 43.1 / 100
#> • Median (IQR): 48.6 (11.2 - 66.1)
#> • Range: 3.8 - 82.1
```
