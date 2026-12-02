#' Compute Composite Pedestrian Walkability Score (0-100)
#'
#' Computes a composite Walk Score-style walkability index (0 to 100) for every
#' junction in a street network by combining distance-decayed accessibility to
#' urban amenities (POIs) with local street-network connectivity (intersection
#' density / node valence).
#'
#' @param network A `walk_network` object produced by [walk_build_network()].
#' @param pois An `sf` points collection containing destination facilities/POIs.
#' @param category_col Optional column name in `pois` identifying amenity categories
#'   (e.g., `"category"` or `"amenity"`).
#' @param category_weights Optional named numeric vector of category weights
#'   (e.g., `c(food = 3, transit = 2, parks = 1)`). Categories not listed receive weight 1.
#' @param time_min Maximum walking budget in minutes (default `15.0`).
#' @param decay Distance/time-decay function passed to [walk_compute_access()]
#'   (default `"exponential"`).
#' @param decay_param Optional numeric decay parameter (default `0.15` for exponential).
#' @param morphology_weight Weight in `[0, 1]` given to local intersection connectivity
#'   versus POI accessibility (default `0.15`).
#' @param n_threads Number of CPU threads to use in parallel (integer >= 1, default `2L`).
#' @param verbose Logical. If `TRUE`, prints score summary.
#'
#' @return A `walk_score` S3 object containing:
#'   \item{nodes}{`sf` points table augmented with `walk_score` (0-100), `poi_score`, and `connectivity_score`.}
#'   \item{edges}{`sf` lines table augmented with `walk_score` (mean of endpoints).}
#'   \item{summary}{Summary statistics (min, mean, median, max, p25, p75).}
#'   \item{network}{The input `walk_network`.}
#' @export
#'
#' @examples
#' data(streets_cusco)
#' net <- walk_build_network(streets_cusco, verbose = FALSE)
#' sample_pois <- net$nodes[seq(1, min(100, nrow(net$nodes)), by = 20), ]
#' ws <- walk_score(net, pois = sample_pois, time_min = 5, verbose = FALSE)
#' print(ws)
walk_score <- function(network,
                       pois,
                       category_col = NULL,
                       category_weights = NULL,
                       time_min = 15.0,
                       decay = c("exponential", "gaussian", "linear", "power", "none"),
                       decay_param = NULL,
                       morphology_weight = 0.15,
                       n_threads = 2L,
                       verbose = TRUE) {
  if (!inherits(network, "walk_network")) {
    cli::cli_abort("{.arg network} must be a {.cls walk_network} object.")
  }
  decay <- match.arg(decay)
  if (!is.numeric(morphology_weight) || length(morphology_weight) != 1L ||
      is.na(morphology_weight) || morphology_weight < 0 || morphology_weight > 1) {
    cli::cli_abort("{.arg morphology_weight} must be a single number in [0, 1].")
  }

  acc <- walk_compute_access(
    network = network,
    pois = pois,
    time_min = time_min,
    category_col = category_col,
    decay = decay,
    decay_param = decay_param,
    n_threads = n_threads,
    verbose = FALSE
  )

  nodes <- acc$nodes
  count_cols <- grep("^access_.*_count$", names(nodes), value = TRUE)

  # Normalize each category score to [0, 100] with diminishing returns (1 - exp(-x))
  cat_scores <- matrix(0.0, nrow = nrow(nodes), ncol = length(count_cols))
  col_weights <- numeric(length(count_cols))

  for (i in seq_along(count_cols)) {
    cname <- count_cols[i]
    raw_val <- nodes[[cname]]
    # Saturating curve: reaching ~3 weighted POIs yields ~95% of category score
    cat_scores[, i] <- 100.0 * (1.0 - exp(-raw_val))

    cat_key <- sub("^access_(.*)_count$", "\\1", cname)
    if (!is.null(category_weights) && cat_key %in% names(category_weights)) {
      col_weights[i] <- as.numeric(category_weights[[cat_key]])
    } else {
      col_weights[i] <- 1.0
    }
  }

  if (sum(col_weights) <= 0) {
    col_weights <- rep(1.0, length(count_cols))
  }
  col_weights <- col_weights / sum(col_weights)
  poi_score <- as.numeric(cat_scores %*% col_weights)
  poi_score[is.na(nodes[[count_cols[1]]])] <- NA_real_

  # Local connectivity component from node degree (0-100)
  morph <- walk_intersection_density(network)
  deg <- morph$nodes$degree
  conn_score <- pmin(100.0, (deg / 4.0) * 100.0)

  total_score <- (1.0 - morphology_weight) * poi_score + morphology_weight * conn_score
  total_score <- pmin(100.0, pmax(0.0, total_score))

  nodes$poi_score <- round(poi_score, 2)
  nodes$connectivity_score <- round(conn_score, 2)
  nodes$walk_score <- round(total_score, 2)

  edges <- network$edges
  u_s <- nodes$walk_score[edges$from_node + 1L]
  v_s <- nodes$walk_score[edges$to_node + 1L]
  edges$walk_score <- round((u_s + v_s) / 2.0, 2)

  valid <- total_score[!is.na(total_score)]
  summary_stats <- list(
    count = length(valid),
    min = if (length(valid) > 0) min(valid) else NA_real_,
    p25 = if (length(valid) > 0) stats::quantile(valid, 0.25)[[1]] else NA_real_,
    median = if (length(valid) > 0) stats::median(valid) else NA_real_,
    mean = if (length(valid) > 0) mean(valid) else NA_real_,
    p75 = if (length(valid) > 0) stats::quantile(valid, 0.75)[[1]] else NA_real_,
    max = if (length(valid) > 0) max(valid) else NA_real_
  )

  out <- structure(
    list(
      nodes = nodes,
      edges = edges,
      summary = summary_stats,
      time_min = time_min,
      decay = decay,
      network = network
    ),
    class = "walk_score"
  )

  if (verbose) {
    print(out)
  }
  out
}

#' Print Method for Walk Score
#'
#' @param x A `walk_score` object.
#' @param ... Additional arguments.
#' @return The `walk_score` object `x`, invisibly.
#' @export
print.walk_score <- function(x, ...) {
  s <- x$summary
  cli::cli_h1("Walkability Composite Score (0-100)")
  cli::cli_bullets(c(
    "v" = paste0("Budget: ", cli::col_blue(sprintf("%.1f min", x$time_min)), " | Decay: ", cli::col_cyan(x$decay)),
    "v" = paste0("Evaluated Junctions: ", cli::col_green(format(s$count, big.mark = ","))),
    "*" = paste0("Mean Score: ", cli::col_yellow(sprintf("%.1f / 100", s$mean))),
    "*" = paste0("Median (IQR): ", sprintf("%.1f (%.1f - %.1f)", s$median, s$p25, s$p75)),
    "*" = paste0("Range: ", sprintf("%.1f - %.1f", s$min, s$max))
  ))
  invisible(x)
}

#' Plot Method for Walk Score
#'
#' @param x A `walk_score` object.
#' @param dark Logical. If `TRUE` (default), uses dark cartographic theme.
#' @param ... Additional arguments.
#' @return A `ggplot` object.
#' @export
plot.walk_score <- function(x, dark = TRUE, ...) {
  if (!requireNamespace("ggplot2", quietly = TRUE)) {
    cli::cli_abort("The {.pkg ggplot2} package is required for plotting.")
  }

  valid_edges <- x$edges[!is.na(x$edges$walk_score), ]
  valid_edges <- valid_edges[order(valid_edges$walk_score), ]

  ggplot2::ggplot() +
    ggplot2::geom_sf(data = valid_edges, ggplot2::aes(color = .data$walk_score), linewidth = 0.5) +
    ggplot2::scale_color_viridis_c(
      name = "Walk Score\n(0 - 100)",
      option = "viridis",
      limits = c(0, 100)
    ) +
    theme_walkability(dark = dark) +
    ggplot2::labs(
      title = sprintf("Composite Walkability Score (%s-Min Walk)", x$time_min),
      subtitle = sprintf("Decay: %s | Mean score: %.1f / 100", x$decay, x$summary$mean)
    )
}
