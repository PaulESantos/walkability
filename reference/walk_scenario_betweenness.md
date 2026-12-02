# Simulate Scenario Closures and Evaluate Betweenness Re-routing

Simulates the pedestrianization or physical closure of selected street
segments and calculates the redistribution of shortest-path betweenness
centrality across the remaining network.

## Usage

``` r
walk_scenario_betweenness(
  network,
  closed_edges = NULL,
  snap_tolerance_m = 0,
  radius_m = NULL,
  verbose = TRUE
)
```

## Arguments

- network:

  A `walk_network` object.

- closed_edges:

  Integer vector of edge row indices to remove.

- snap_tolerance_m:

  Snapping tolerance in meters for network repair. Default is 0.0.

- radius_m:

  Optional metric search cutoff in meters.

- verbose:

  Logical.

## Value

A `walk_scenario_betweenness` S3 object containing comparison metrics,
augmented edges with delta betweenness, and top diverted streets.

## Examples

``` r
if (requireNamespace("igraph", quietly = TRUE)) {
  data(streets_cusco)
  net <- walk_build_network(streets_cusco, verbose = FALSE)
  sim <- walk_scenario_betweenness(net, closed_edges = c(5, 10))
  print(sim)
}
#> ℹ Computing baseline network betweenness...
#> ℹ Simulating closure of 2 segments and rebuilding topology...
#> ℹ Recomputing post-closure betweenness...
#> 
#> ── Walkability: Closure Simulation & Betweenness Redistribution ────────────────
#> ℹ Closed segments: 2 (259.6 m removed)
#> ℹ Maximum betweenness increase (Δ): 584
#> 
#> ── Top Diverted Streets Post-Closure: ──
#> 
#>  # ID           Name        Type Length (m) Base Betweenness
#>    59 Carmen Quicllo residential      162.1              372
#>   287   Pulluchapata     service       98.5             1048
#>   286   Pulluchapata     service        6.9             1945
#>   283     San Andrés residential       14.4             1997
#>   532   Calle Matara residential      123.1              255
#>  Post-Closure Betweenness Increase (Delta) Post-Closure Norm
#>                       956              584              3.88
#>                      1525              477              6.19
#>                      2402              457              9.74
#>                      2452              455              9.95
#>                       591              336              2.40
```
