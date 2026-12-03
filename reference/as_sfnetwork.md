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
lines <- sf::st_sfc(
  sf::st_linestring(matrix(c(0, 0, 100, 0), ncol = 2, byrow = TRUE)),
  sf::st_linestring(matrix(c(100, 0, 100, 100), ncol = 2, byrow = TRUE)),
  crs = 32719
)
net <- walk_build_network(sf::st_sf(geometry = lines), split_shared_nodes = FALSE, verbose = FALSE)
if (requireNamespace("sfnetworks", quietly = TRUE)) {
  sfn <- as_sfnetwork(net)
  inherits(sfn, "sfnetwork")
}
#> [1] TRUE
```
