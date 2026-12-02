#' Aggregate Walkability Metrics to a Spatial Grid
#'
#' Aggregates node-level walkability metrics (reachable network length, intersection
#' morphology, POI accessibility, or composite walk score) onto a regular square
#' or hexagonal spatial grid for neighborhood-scale comparison.
#'
#' @param x A `walk_network`, `walk_reach`, `walk_morphology`, `walk_access`, or
#'   `walk_score` object.
#' @param cellsize_m Numeric grid cell size in meters (default `250`).
#' @param hex Logical. If `TRUE` (default), generates hexagonal cells; if `FALSE`,
#'   generates square cells.
#'
#' @return A `walk_grid` S3 object containing:
#'   \item{grid}{`sf` POLYGON collection of non-empty grid cells with aggregated metrics.}
#'   \item{cellsize_m}{The cell size in meters.}
#'   \item{hex}{Logical indicating hexagonal vs square grid.}
#'   \item{metric_col}{Primary numeric metric column name for plotting.}
#' @export
#'
#' @examples
#' data(streets_cusco)
#' net <- walk_build_network(streets_cusco, verbose = FALSE)
#' gr <- walk_aggregate_grid(net, cellsize_m = 300, hex = TRUE)
#' print(gr)
walk_aggregate_grid <- function(x, cellsize_m = 250, hex = TRUE) {
  if (!inherits(x, c("walk_network", "walk_reach", "walk_morphology", "walk_access", "walk_score"))) {
    cli::cli_abort("{.arg x} must be a {.cls walk_network}, {.cls walk_reach}, {.cls walk_morphology}, {.cls walk_access}, or {.cls walk_score} object.")
  }
  if (!is.numeric(cellsize_m) || length(cellsize_m) != 1L || !is.finite(cellsize_m) || cellsize_m <= 0) {
    cli::cli_abort("{.arg cellsize_m} must be a single finite, strictly positive number.")
  }

  nodes <- x$nodes
  net <- if (inherits(x, "walk_network")) x else x$network

  # Ensure intersection degree is available if net is present
  if (!"degree" %in% names(nodes) && !is.null(net)) {
    morph <- walk_intersection_density(net)
    nodes$degree <- morph$nodes$degree
  }

  grid_sfc <- sf::st_make_grid(nodes, cellsize = cellsize_m, square = !isTRUE(hex))
  grid_sf <- sf::st_sf(cell_id = seq_along(grid_sfc), geometry = grid_sfc)
  cell_area_km2 <- as.numeric(sf::st_area(grid_sf)) / 1e6

  joined <- sf::st_intersects(grid_sf, nodes)
  non_empty <- lengths(joined) > 0L
  grid_sf <- grid_sf[non_empty, ]
  joined <- joined[non_empty]
  grid_sf$area_km2 <- cell_area_km2[non_empty]
  grid_sf$n_nodes <- lengths(joined)

  if ("degree" %in% names(nodes)) {
    deg_vec <- nodes$degree
    grid_sf$n_intersections <- vapply(joined, function(idx) sum(deg_vec[idx] >= 3L, na.rm = TRUE), integer(1L))
    grid_sf$n_cul_de_sacs <- vapply(joined, function(idx) sum(deg_vec[idx] == 1L, na.rm = TRUE), integer(1L))
    grid_sf$intersection_density_km2 <- grid_sf$n_intersections / grid_sf$area_km2
  }

  if ("reachable_length_km" %in% names(nodes)) {
    r_vec <- nodes$reachable_length_km
    grid_sf$mean_reach_km <- vapply(joined, function(idx) {
      v <- r_vec[idx]
      if (all(is.na(v))) NA_real_ else mean(v, na.rm = TRUE)
    }, numeric(1L))
  }

  if ("walk_score" %in% names(nodes)) {
    ws_vec <- nodes$walk_score
    grid_sf$mean_walk_score <- vapply(joined, function(idx) {
      v <- ws_vec[idx]
      if (all(is.na(v))) NA_real_ else mean(v, na.rm = TRUE)
    }, numeric(1L))
  }

  acc_cols <- grep("^access_.*_count$", names(nodes), value = TRUE)
  for (ac in acc_cols) {
    a_vec <- nodes[[ac]]
    grid_sf[[paste0("mean_", ac)]] <- vapply(joined, function(idx) {
      v <- a_vec[idx]
      if (all(is.na(v))) NA_real_ else mean(v, na.rm = TRUE)
    }, numeric(1L))
  }

  metric_col <- if ("mean_walk_score" %in% names(grid_sf)) {
    "mean_walk_score"
  } else if ("mean_reach_km" %in% names(grid_sf)) {
    "mean_reach_km"
  } else if (length(acc_cols) > 0L) {
    paste0("mean_", acc_cols[1])
  } else {
    "intersection_density_km2"
  }

  structure(
    list(
      grid = grid_sf,
      cellsize_m = cellsize_m,
      hex = isTRUE(hex),
      metric_col = metric_col,
      network = net
    ),
    class = "walk_grid"
  )
}

#' Print Method for Walk Grid
#'
#' @param x A `walk_grid` object.
#' @param ... Additional arguments.
#' @return The `walk_grid` object `x`, invisibly.
#' @export
print.walk_grid <- function(x, ...) {
  cli::cli_h1("Walkability Spatial Grid Summary")
  cli::cli_bullets(c(
    "v" = paste0("Geometry: ", cli::col_blue(if (x$hex) "Hexagonal" else "Square"), " (", x$cellsize_m, " m)"),
    "v" = paste0("Active Cells: ", cli::col_green(nrow(x$grid))),
    "*" = paste0("Primary Metric: ", cli::col_yellow(x$metric_col)),
    "*" = paste0("Mean Value: ", sprintf("%.2f", mean(x$grid[[x$metric_col]], na.rm = TRUE)))
  ))
  invisible(x)
}

#' Plot Method for Walk Grid
#'
#' @param x A `walk_grid` object.
#' @param metric Optional column name in `x$grid` to visualize.
#' @param dark Logical. If `TRUE` (default), uses dark cartographic theme.
#' @param ... Additional arguments.
#' @return A `ggplot` object.
#' @export
plot.walk_grid <- function(x, metric = NULL, dark = TRUE, ...) {
  if (!requireNamespace("ggplot2", quietly = TRUE)) {
    cli::cli_abort("The {.pkg ggplot2} package is required for plotting.")
  }

  col_name <- if (!is.null(metric) && metric %in% names(x$grid)) metric else x$metric_col
  ggplot2::ggplot() +
    ggplot2::geom_sf(data = x$grid, ggplot2::aes(fill = .data[[col_name]]), color = NA, alpha = 0.85) +
    ggplot2::scale_fill_viridis_c(name = col_name, option = "viridis") +
    theme_walkability(dark = dark) +
    ggplot2::labs(
      title = sprintf("Spatial Grid Aggregation (%s m %s)", x$cellsize_m, if (x$hex) "hexagons" else "squares"),
      subtitle = sprintf("Metric: %s | %d active cells", col_name, nrow(x$grid))
    )
}

#' Flag Peripheral Nodes Subject to Study-Area Edge Effects
#'
#' Marks network nodes lying within `margin_m` meters of the study-area boundary
#' (following Gil, 2017), where truncated streets artificially reduce reachable
#' length, accessibility, and centrality metrics.
#'
#' @param x A `walk_network`, `walk_reach`, `walk_access`, or `walk_score` object.
#' @param margin_m Buffer distance inward from the boundary in meters (default `750`,
#'   matching a 10-minute walk at 4.5 km/h).
#' @param boundary Optional `sf` polygon defining the study area. If `NULL`,
#'   uses the convex hull of `x$nodes`.
#'
#' @return The input object `x` with `nodes$edge_effect` (`TRUE` if within `margin_m`
#'   of the boundary) and `nodes$dist_to_boundary_m`.
#' @export
#'
#' @examples
#' data(streets_cusco)
#' net <- walk_build_network(streets_cusco, verbose = FALSE)
#' net_flagged <- walk_flag_edge_effect(net, margin_m = 250)
#' table(net_flagged$nodes$edge_effect)
walk_flag_edge_effect <- function(x, margin_m = 750, boundary = NULL) {
  if (!inherits(x, c("walk_network", "walk_reach", "walk_access", "walk_score"))) {
    cli::cli_abort("{.arg x} must be a {.cls walk_network}, {.cls walk_reach}, {.cls walk_access}, or {.cls walk_score} object.")
  }
  if (!is.numeric(margin_m) || length(margin_m) != 1L || !is.finite(margin_m) || margin_m <= 0) {
    cli::cli_abort("{.arg margin_m} must be a single finite, strictly positive number.")
  }

  nodes <- x$nodes
  bnd <- if (!is.null(boundary)) {
    sf::st_boundary(sf::st_union(sf::st_transform(boundary, sf::st_crs(nodes))))
  } else {
    sf::st_boundary(sf::st_convex_hull(sf::st_union(nodes)))
  }

  dist_m <- as.numeric(sf::st_distance(nodes, bnd))
  x$nodes$dist_to_boundary_m <- dist_m
  x$nodes$edge_effect <- dist_m <= margin_m
  x
}
