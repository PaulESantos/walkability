# Download OpenStreetMap Street Network Data

Downloads walkable street networks using OpenStreetMap via the `osmdata`
package.

## Usage

``` r
walk_download_osm(
  place_name,
  buffer_m = 2000,
  network_type = c("walk", "sidewalk")
)
```

## Arguments

- place_name:

  Character. Geographic name to query (e.g. `"Curitiba, Brazil"`).

- buffer_m:

  Buffer distance in meters around the bounding box. Default is 2000
  meters.

- network_type:

  Character. `"walk"` (default) downloads all walkable streets, paths,
  and connectors; `"sidewalk"` focuses on dedicated pedestrian/sidewalk
  infrastructure (`footway`, `pedestrian`, `path`, `steps`,
  `living_street`, `corridor`).

## Value

An `sf` data frame with line geometries.

## Examples

``` r
# \donttest{
if (interactive() && requireNamespace("osmdata", quietly = TRUE)) {
  streets <- walk_download_osm("Miraflores, Lima, Peru", buffer_m = 500)
}
# }
```
