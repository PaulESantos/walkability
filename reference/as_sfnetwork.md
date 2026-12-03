# Convert Walk Network to sfnetworks Graph

Converts a `walk_network` object into an `sfnetwork` from the
`sfnetworks` package for seamless integration with spatial graph routing
and tidygraph analysis workflows.

## Usage

``` r
as_sfnetwork(x, ...)

# S3 method for class 'walk_network'
as_sfnetwork(x, directed = FALSE, ...)
```

## Arguments

- x:

  A `walk_network` object.

- ...:

  Additional arguments passed to methods.

- directed:

  Logical. If `TRUE`, creates a directed graph. Default is `FALSE`
  (undirected pedestrian network).

## Value

An `sfnetwork` object if `sfnetworks` is installed.

## Examples

``` r
data(streets_cusco)
net <- walk_build_network(streets_cusco, verbose = FALSE)
if (requireNamespace("sfnetworks", quietly = TRUE)) {
  sfn <- as_sfnetwork(net)
  print(sfn)
}
#> # A sfnetwork with 592 nodes and 809 edges
#> #
#> # CRS:  EPSG:32719 
#> #
#> # An undirected multigraph with 1 component with spatially explicit edges
#> #
#> # Node data: 592 × 4 (active)
#>   node_id component is_giant           geometry
#>     <int>     <int> <lgl>           <POINT [m]>
#> 1       0       557 TRUE     (177744.5 8503236)
#> 2       1       557 TRUE     (178153.6 8503156)
#> 3       2       557 TRUE     (177922.9 8503815)
#> 4       3       557 TRUE     (177312.1 8503514)
#> 5       4       557 TRUE     (177600.8 8503559)
#> 6       5       557 TRUE       (177215 8503174)
#> # ℹ 586 more rows
#> #
#> # Edge data: 809 × 12
#>    from    to osm_id name  highway street_id                  geometry from_node
#>   <int> <int> <chr>  <chr> <chr>       <int>          <LINESTRING [m]>     <int>
#> 1     1   528 48197… Puen… tertia…         2 (177744.5 8503236, 17774…         0
#> 2     2   476 48198… Aven… primary         4 (178153.6 8503156, 17814…         1
#> 3     3   271 48198… Siet… reside…         5 (177922.9 8503815, 17792…         2
#> # ℹ 806 more rows
#> # ℹ 4 more variables: to_node <int>, length_m <dbl>, travel_time_s <dbl>,
#> #   is_giant <lgl>
```
