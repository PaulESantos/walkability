# Compute Network Circuity (Detour Ratio) for Sampled Junctions

Evaluates path directness by comparing network shortest-path distances
against Euclidean straight-line distances. High circuity signifies
indirect, circuitous street patterns and cul-de-sacs.

## Usage

``` r
walk_compute_circuity(
  network,
  sample_size = 500,
  time_min = 10,
  cutoff_s = NULL,
  seed = NULL
)
```

## Arguments

- network:

  A `walk_network` object.

- sample_size:

  Number of random junctions to sample. Default is 500.

- time_min:

  Walking time budget in minutes (default is 10.0 minutes).

- cutoff_s:

  Optional walking time budget in seconds (default is `NULL`). If
  provided, it overrides `time_min`.

- seed:

  Optional integer random seed for reproducible junction sampling.

## Value

A `tibble` with node IDs and calculated detour ratios.

## Examples

``` r
data(streets_cusco)
net <- walk_build_network(streets_cusco, verbose = FALSE)
circ <- walk_compute_circuity(net, sample_size = 25, time_min = 5, seed = 42)
head(circ)
#> # A tibble: 6 × 4
#>   node_id mean_circuity max_circuity destinations_reached
#>     <int>         <dbl>        <dbl>                <int>
#> 1     560          1.50         2.90                   31
#> 2     320          1.23         2.19                  200
#> 3     152          1.24         1.53                  201
#> 4      73          1.22         1.72                  148
#> 5     227          1.05         1.09                    3
#> 6     145          1.18         1.51                  115
```
