# Compute POI accessibility with distance-decay weighting and k-nearest mean travel time.

Compute POI accessibility with distance-decay weighting and k-nearest
mean travel time.

## Usage

``` r
rust_compute_access_decay(
  n_nodes,
  head_num,
  to,
  wt,
  target_nodes,
  poi_nodes,
  poi_weights,
  cutoff,
  decay_type,
  decay_param,
  k_nearest,
  num_threads
)
```

## Arguments

- n_nodes:

  Total number of nodes.

- head_num:

  CSR head array.

- to:

  CSR destination array.

- wt:

  CSR travel time array (seconds).

- target_nodes:

  Indices of nodes to compute accessibility for (0-indexed).

- poi_nodes:

  Vector of node indices where POIs are situated.

- poi_weights:

  Vector of weights for each POI.

- cutoff:

  Travel time cutoff in seconds.

- decay_type:

  Integer code: 0 = none, 1 = exponential, 2 = gaussian, 3 = linear, 4 =
  power.

- decay_param:

  Decay parameter (beta for exp/power, sigma_s for gaussian).

- k_nearest:

  Number of nearest POIs for mean travel time calculation (\>= 1).

- num_threads:

  Number of worker threads (\>= 1).

## Value

A named `list` with `accessible_score`, `min_time_s`, and
`k_nearest_time_s`.
