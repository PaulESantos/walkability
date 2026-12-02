# Download OpenStreetMap Points of Interest (POIs)

Downloads urban amenities and points of interest from OpenStreetMap via
the `osmdata` package, converting polygon features (e.g. parks,
hospitals, schools) into point centroids for pedestrian accessibility
analysis.

## Usage

``` r
walk_download_pois(
  place_name,
  categories = c("food", "health", "education", "transit", "parks"),
  buffer_m = 2000
)
```

## Arguments

- place_name:

  Character. Geographic name to query (e.g. `"Cusco, Peru"`).

- categories:

  Character vector of amenity groups to retrieve. Supported values:
  `"food"`, `"health"`, `"education"`, `"transit"`, `"parks"`,
  `"retail"`.

- buffer_m:

  Buffer distance in meters around the bounding box (default `2000`).

## Value

An `sf` POINT collection with columns `osm_id`, `name`, `category`, and
`geometry`.

## Examples

``` r
# \donttest{
if (interactive() && requireNamespace("osmdata", quietly = TRUE)) {
  pois <- walk_download_pois("Miraflores, Lima, Peru", categories = c("food", "parks"))
}
# }
```
