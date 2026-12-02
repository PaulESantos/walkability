# Compare Baseline and Intervention Scenarios

Compares structural topology and reachable walkable network length
between a baseline street network and an intervention scenario (e.g.
street closures).

## Usage

``` r
walk_compare_scenarios(base, scenario, time_min = 10, verbose = TRUE)
```

## Arguments

- base:

  Baseline `walk_network` object.

- scenario:

  Modified `walk_network` (or `walk_scenario`) object.

- time_min:

  Walking budget in minutes for reach comparison (default 10.0 min).

- verbose:

  Logical. If `TRUE`, prints comparison summary.

## Value

A `walk_comparison` S3 object.

## Examples

``` r
data(streets_cusco)
net <- walk_build_network(streets_cusco, verbose = FALSE)
cierre <- walk_scenario_close(net, edge_indices = c(5, 12), name = "Peatonalizacion Central")
comp <- walk_compare_scenarios(base = net, scenario = cierre, time_min = 5, verbose = FALSE)
print(comp)
#> 
#> ── Walkability Scenario Comparison ─────────────────────────────────────────────
#> ℹ Evaluation budget: 5 minutes at 4.5 km/h
#>                      Metric   Base Scenario Delta
#>                 Total Edges 809.00   807.00 -2.00
#>         Network Length (km)  39.27    39.03 -0.24
#>       Giant Component Nodes 592.00   592.00  0.00
#>  Total Connected Components   1.00     1.00  0.00
#>             Mean Reach (km)   6.03     5.95 -0.08
#>              Max Reach (km)  10.17    10.13 -0.04
```
