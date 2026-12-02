#' Download OpenStreetMap Street Network Data
#'
#' Downloads walkable street networks using OpenStreetMap via the `osmdata` package.
#'
#' @param place_name Character. Geographic name to query (e.g. `"Curitiba, Brazil"`).
#' @param buffer_m Buffer distance in meters around the bounding box. Default is 2000 meters.
#' @param network_type Character. `"walk"` (default) downloads all walkable streets,
#'   paths, and connectors; `"sidewalk"` focuses on dedicated pedestrian/sidewalk
#'   infrastructure (`footway`, `pedestrian`, `path`, `steps`, `living_street`, `corridor`).
#'
#' @return An `sf` data frame with line geometries.
#' @export
#'
#' @examples
#' \donttest{
#' if (interactive() && requireNamespace("osmdata", quietly = TRUE)) {
#'   streets <- walk_download_osm("Miraflores, Lima, Peru", buffer_m = 500)
#' }
#' }
walk_download_osm <- function(place_name, buffer_m = 2000, network_type = c("walk", "sidewalk")) {
  network_type <- match.arg(network_type)
  if (!requireNamespace("osmdata", quietly = TRUE)) {
    cli::cli_abort("The {.pkg osmdata} package is required for OSM downloads. Please install it with {.code install.packages('osmdata')}.")
  }

  cli::cli_alert_info("Querying OpenStreetMap for: {place_name}...")

  bb <- tryCatch(
    osmdata::getbb(place_name, format_out = "matrix"),
    error = function(e) {
      cli::cli_abort(c(
        "Could not retrieve a bounding box from OpenStreetMap.",
        "i" = conditionMessage(e)
      ))
    }
  )
  if (is.null(bb)) {
    cli::cli_abort("Could not resolve bounding box for place: {place_name}")
  }

  if (is.numeric(buffer_m) && length(buffer_m) == 1L && is.finite(buffer_m) && buffer_m > 0) {
    lat_mid <- mean(bb["y", ])
    dlat <- buffer_m / 111320.0
    dlon <- buffer_m / (111320.0 * max(0.01, cos(lat_mid * pi / 180.0)))
    bb["x", 1] <- bb["x", 1] - dlon
    bb["x", 2] <- bb["x", 2] + dlon
    bb["y", 1] <- bb["y", 1] - dlat
    bb["y", 2] <- bb["y", 2] + dlat
  }

  # Build overpass query for walkable highways
  hw_values <- if (network_type == "sidewalk") {
    c("footway", "pedestrian", "path", "steps", "living_street", "corridor")
  } else {
    c(
      "residential", "living_street", "pedestrian", "footway",
      "path", "steps", "cycleway", "corridor", "unclassified", "service",
      "primary", "secondary", "tertiary",
      "primary_link", "secondary_link", "tertiary_link"
    )
  }
  q <- osmdata::opq(bbox = bb)
  q <- osmdata::add_osm_feature(q, key = "highway", value = hw_values)

  osm_data <- tryCatch(
    osmdata::osmdata_sf(q),
    error = function(e) {
      cli::cli_abort(c(
        "Could not download street data from the Overpass API.",
        "i" = "Check the network connection or try again later.",
        "x" = conditionMessage(e)
      ))
    }
  )
  lines <- osm_data$osm_lines

  if (is.null(lines) || nrow(lines) == 0) {
    cli::cli_abort("No street segments found for {place_name}.")
  }

  # Exclude explicitly non-walkable or private segments
  if ("foot" %in% names(lines)) {
    fv <- tolower(as.character(lines$foot))
    lines <- lines[is.na(fv) | !fv %in% c("no", "private"), ]
  }
  if ("access" %in% names(lines)) {
    av <- tolower(as.character(lines$access))
    lines <- lines[is.na(av) | !av %in% c("no", "private"), ]
  }

  cli::cli_alert_success("Retrieved {nrow(lines)} street segments from OpenStreetMap.")
  lines
}

#' Download OpenStreetMap Points of Interest (POIs)
#'
#' Downloads urban amenities and points of interest from OpenStreetMap via the
#' `osmdata` package, converting polygon features (e.g. parks, hospitals, schools)
#' into point centroids for pedestrian accessibility analysis.
#'
#' @param place_name Character. Geographic name to query (e.g. `"Cusco, Peru"`).
#' @param categories Character vector of amenity groups to retrieve. Supported
#'   values: `"food"`, `"health"`, `"education"`, `"transit"`, `"parks"`, `"retail"`.
#' @param buffer_m Buffer distance in meters around the bounding box (default `2000`).
#'
#' @return An `sf` POINT collection with columns `osm_id`, `name`, `category`, and `geometry`.
#' @export
#'
#' @examples
#' \donttest{
#' if (interactive() && requireNamespace("osmdata", quietly = TRUE)) {
#'   pois <- walk_download_pois("Miraflores, Lima, Peru", categories = c("food", "parks"))
#' }
#' }
walk_download_pois <- function(place_name,
                               categories = c("food", "health", "education", "transit", "parks"),
                               buffer_m = 2000) {
  if (!requireNamespace("osmdata", quietly = TRUE)) {
    cli::cli_abort("The {.pkg osmdata} package is required for OSM downloads. Please install it with {.code install.packages('osmdata')}.")
  }

  bb <- tryCatch(
    osmdata::getbb(place_name, format_out = "matrix"),
    error = function(e) {
      cli::cli_abort(c(
        "Could not retrieve a bounding box from OpenStreetMap.",
        "i" = conditionMessage(e)
      ))
    }
  )
  if (is.null(bb)) {
    cli::cli_abort("Could not resolve bounding box for place: {place_name}")
  }

  if (is.numeric(buffer_m) && length(buffer_m) == 1L && is.finite(buffer_m) && buffer_m > 0) {
    lat_mid <- mean(bb["y", ])
    dlat <- buffer_m / 111320.0
    dlon <- buffer_m / (111320.0 * max(0.01, cos(lat_mid * pi / 180.0)))
    bb["x", 1] <- bb["x", 1] - dlon
    bb["x", 2] <- bb["x", 2] + dlon
    bb["y", 1] <- bb["y", 1] - dlat
    bb["y", 2] <- bb["y", 2] + dlat
  }

  tag_specs <- list(
    food = list(key = "shop", values = c("supermarket", "convenience", "bakery", "greengrocer")),
    health = list(key = "amenity", values = c("hospital", "clinic", "pharmacy", "doctors")),
    education = list(key = "amenity", values = c("school", "university", "college", "kindergarten")),
    transit = list(key = "public_transport", values = c("stop_position", "platform", "station")),
    parks = list(key = "leisure", values = c("park", "playground", "garden")),
    retail = list(key = "amenity", values = c("bank", "post_office", "marketplace", "cafe", "restaurant"))
  )

  selected <- intersect(tolower(categories), names(tag_specs))
  if (length(selected) == 0L) {
    cli::cli_abort("No valid POI categories selected. Choose from: {paste(names(tag_specs), collapse = ', ')}.")
  }

  cli::cli_alert_info("Querying OpenStreetMap POIs for: {place_name} ({paste(selected, collapse = ', ')})...")
  poi_list <- list()

  for (cat in selected) {
    spec <- tag_specs[[cat]]
    q <- osmdata::add_osm_feature(osmdata::opq(bbox = bb), key = spec$key, value = spec$values)
    res <- tryCatch(osmdata::osmdata_sf(q), error = function(e) NULL)
    if (is.null(res)) next

    pts <- res$osm_points
    polys <- res$osm_polygons
    parts <- list()

    if (!is.null(pts) && nrow(pts) > 0L) {
      parts[[1L]] <- sf::st_sf(
        osm_id = if ("osm_id" %in% names(pts)) as.character(pts$osm_id) else as.character(seq_len(nrow(pts))),
        name = if ("name" %in% names(pts)) as.character(pts$name) else NA_character_,
        category = cat,
        geometry = sf::st_geometry(pts)
      )
    }
    if (!is.null(polys) && nrow(polys) > 0L) {
      cents <- suppressWarnings(sf::st_centroid(sf::st_make_valid(sf::st_geometry(polys))))
      parts[[length(parts) + 1L]] <- sf::st_sf(
        osm_id = if ("osm_id" %in% names(polys)) as.character(polys$osm_id) else paste0("poly_", seq_len(nrow(polys))),
        name = if ("name" %in% names(polys)) as.character(polys$name) else NA_character_,
        category = cat,
        geometry = cents
      )
    }
    if (length(parts) > 0L) {
      poi_list[[cat]] <- do.call(rbind, parts)
    }
  }

  if (length(poi_list) == 0L) {
    cli::cli_abort("No POI features found for {place_name}.")
  }

  out <- do.call(rbind, poi_list)
  rownames(out) <- NULL
  cli::cli_alert_success("Retrieved {nrow(out)} POIs across {length(poi_list)} categories.")
  out
}
