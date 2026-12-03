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
lines <- sf::st_sfc(
  sf::st_linestring(matrix(c(0, 0, 100, 0), ncol = 2, byrow = TRUE)),
  sf::st_linestring(matrix(c(100, 0, 100, 100), ncol = 2, byrow = TRUE)),
  crs = 32719
)
net <- walk_build_network(sf::st_sf(geometry = lines), split_shared_nodes = FALSE, verbose = FALSE)
if (requireNamespace("tidygraph", quietly = TRUE)) {
  tg <- as_tidygraph(net)
  inherits(tg, "tbl_graph")
}
#> [1] TRUE
```
