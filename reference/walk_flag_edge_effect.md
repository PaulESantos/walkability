# Flag Peripheral Nodes Subject to Study-Area Edge Effects

Marks network nodes lying within `margin_m` meters of the study-area
boundary (following Gil, 2017), where truncated streets artificially
reduce reachable length, accessibility, and centrality metrics.

## Usage

``` r
walk_flag_edge_effect(x, margin_m = 750, boundary = NULL)
```

## Arguments

- x:

  A `walk_network`, `walk_reach`, `walk_access`, or `walk_score` object.

- margin_m:

  Buffer distance inward from the boundary in meters (default `750`,
  matching a 10-minute walk at 4.5 km/h).

- boundary:

  Optional `sf` polygon defining the study area. If `NULL`, uses the
  convex hull of `x$nodes`.

## Value

The input object `x` with `nodes$edge_effect` (`TRUE` if within
`margin_m` of the boundary) and `nodes$dist_to_boundary_m`.

## Examples

``` r
data(streets_cusco)
net <- walk_build_network(streets_cusco, verbose = FALSE)
net_flagged <- walk_flag_edge_effect(net, margin_m = 250)
table(net_flagged$nodes$edge_effect)
#> 
#> FALSE  TRUE 
#>   483   109 
```
