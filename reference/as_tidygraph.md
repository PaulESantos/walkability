# Convert Walk Network to tidygraph tbl_graph

Converts a `walk_network` object into a `tbl_graph` from the `tidygraph`
package.

## Usage

``` r
as_tidygraph(x, ...)

# S3 method for class 'walk_network'
as_tidygraph(x, directed = FALSE, ...)
```

## Arguments

- x:

  A `walk_network` object.

- ...:

  Additional arguments passed to methods.

- directed:

  Logical. If `TRUE`, creates a directed graph. Default is `FALSE`.

## Value

A `tbl_graph` object if `tidygraph` is installed.

## Examples

``` r
data(streets_cusco)
net <- walk_build_network(streets_cusco, verbose = FALSE)
if (requireNamespace("tidygraph", quietly = TRUE)) {
  tg <- as_tidygraph(net)
  print(tg)
}
#> # A tbl_graph: 592 nodes and 809 edges
#> #
#> # An undirected multigraph with 1 component
#> #
#> # Node Data: 592 × 4 (active)
#>    node_id component is_giant           geometry
#>      <int>     <int> <lgl>           <POINT [m]>
#>  1       0        95 TRUE     (177744.5 8503236)
#>  2       1        95 TRUE     (178153.6 8503156)
#>  3       2        95 TRUE     (177922.9 8503815)
#>  4       3        95 TRUE     (177312.1 8503514)
#>  5       4        95 TRUE     (177600.8 8503559)
#>  6       5        95 TRUE       (177215 8503174)
#>  7       6        95 TRUE       (177258 8503614)
#>  8       7        95 TRUE     (177037.2 8503334)
#>  9       8        95 TRUE     (176986.9 8503578)
#> 10       9        95 TRUE     (176938.6 8503544)
#> # ℹ 582 more rows
#> #
#> # Edge Data: 809 × 12
#>    from    to osm_id name  highway street_id                  geometry from_node
#>   <int> <int> <chr>  <chr> <chr>       <int>          <LINESTRING [m]>     <int>
#> 1     1   528 48197… Puen… tertia…         2 (177744.5 8503236, 17774…         0
#> 2     2   476 48198… Aven… primary         4 (178153.6 8503156, 17814…         1
#> 3     3   271 48198… Siet… reside…         5 (177922.9 8503815, 17792…         2
#> # ℹ 806 more rows
#> # ℹ 4 more variables: to_node <int>, length_m <dbl>, travel_time_s <dbl>,
#> #   is_giant <lgl>
```
