#' Build Walkable Graph Network from Street Data
#'
#' Converts user-supplied or downloaded spatial street data into a clean,
#' pedestrian-routing graph structure. Computes edge travel times at a constant
#' walking speed, optionally performs geometric repairs (planarization, endpoint
#' snapping) at the user's discretion, and prepares Compressed Sparse Row (CSR)
#' topology via compiled Rust.
#'
#' @param data An `sf` object with `LINESTRING` or `MULTILINESTRING` geometries.
#' @param crs Optional target metric CRS (e.g. `EPSG:32722` or `"auto"` to automatically infer
#'   the appropriate local UTM zone). If provided and `data` is in a different CRS, it will be projected.
#' @param walk_speed_kmh Walking design speed in km/h (default is 4.5 km/h,
#'   the international pedestrian planning standard, approx. 1.25 m/s).
#' @param repair Logical. If `TRUE`, applies the requested topological cleaning
#'   (`planarize`, `snap_tolerance_m`). If `FALSE`, preserves geometry exactly as provided.
#' @param planarize Logical. If `TRUE` and `repair = TRUE`, splits crossing lines
#'   at intersections to create valid routing junctions.
#' @param snap_tolerance_m Numeric. Threshold in meters to snap endpoint gaps.
#'   Default is 0.0 (no snapping). A value between 2.0 and 5.0 is recommended for
#'   imperfect street databases.
#' @param consolidate_tolerance_m Numeric. Threshold in meters to merge nearby
#'   intersection nodes (e.g. divided-road junctions or roundabouts) when `repair = TRUE`.
#'   Default is `0.0` (no consolidation). Values of `10.0` to `15.0` are typical.
#' @param split_shared_nodes Logical. If `TRUE` (default), splits linestrings at
#'   shared interior vertices (e.g. T-junctions where an OSM way passes through
#'   another way's endpoint without being split) while respecting grade separation.
#' @param elevation Optional elevation source (`terra::SpatRaster` DEM or `NULL`).
#'   If provided (or if `data` has Z coordinates), computes directed uphill/downhill
#'   walking speeds using `speed_fun`.
#' @param speed_fun Walking speed model: `"constant"` (default, flat `walk_speed_kmh`),
#'   `"tobler"` (Tobler's hiking function), or `"higgins"` (Higgins 2021 GPS-calibrated
#'   urban pedestrian function).
#' @param steps_factor Numeric multiplier in `(0, 1]` applied to walking speed on
#'   `highway == "steps"` segments (default `0.5`).
#' @param keep_components Character. Either `"largest"` (default) to extract the
#'   main connected pedestrian network, or `"all"` to retain disconnected fragments.
#' @param drop_classes Character vector of road classes to exclude (e.g. `c("motorway", "trunk")`).
#'   Only applied if a `class` or `highway` column is present in `data`.
#' @param drop_subclasses Logical. If `TRUE`, drops non-network subclasses like
#'   sidewalk, crosswalk, cycle_crossing, driveway, and parking_aisle if metadata exists.
#' @param verbose Logical. If `TRUE`, prints a summary of network construction.
#'
#' @return A `walk_network` S3 object containing:
#'   \item{nodes}{`sf` point collection with node coordinates and IDs.}
#'   \item{edges}{`sf` line collection with `length_m`, `travel_time_s`, from-node, to-node.}
#'   \item{csr}{List with Compressed Sparse Row topology arrays (`head`, `to`, `wt`, `wl`, `comp`).}
#'   \item{walk_speed_kmh}{The walking speed used.}
#'   \item{giant_comp_id}{ID of the giant connected component.}
#'   \item{crs}{The coordinate reference system of the network.}
#' @export
#'
#' @examples
#' data(streets_cusco)
#' net <- walk_build_network(streets_cusco, verbose = FALSE)
#' print(net)
walk_build_network <- function(data,
                               crs = NULL,
                               walk_speed_kmh = 4.5,
                               repair = FALSE,
                               planarize = FALSE,
                               snap_tolerance_m = 0.0,
                               consolidate_tolerance_m = 0.0,
                               split_shared_nodes = TRUE,
                               elevation = NULL,
                               speed_fun = c("constant", "tobler", "higgins"),
                               steps_factor = 0.5,
                               keep_components = c("largest", "all"),
                               drop_classes = c("motorway", "trunk"),
                               drop_subclasses = TRUE,
                               verbose = TRUE) {
  keep_components <- match.arg(keep_components)
  speed_fun <- match.arg(speed_fun)

  if (!inherits(data, "sf")) {
    cli::cli_abort("{.arg data} must be an {.cls sf} object.")
  }

  if (!is.numeric(walk_speed_kmh) || length(walk_speed_kmh) != 1L ||
      is.na(walk_speed_kmh) || !is.finite(walk_speed_kmh) || walk_speed_kmh <= 0) {
    cli::cli_abort("{.arg walk_speed_kmh} must be a single finite, strictly positive number.")
  }

  # Reproject to metric CRS if requested
  if (!is.null(crs)) {
    if (identical(crs, "auto")) {
      if (sf::st_is_longlat(data)) {
        wgs84_sf <- sf::st_transform(data, 4326)
        bb <- sf::st_bbox(wgs84_sf)
        lon_c <- (bb["xmin"] + bb["xmax"]) / 2
        lat_c <- (bb["ymin"] + bb["ymax"]) / 2
        utm_z <- floor((lon_c + 180) / 6) + 1
        epsg_utm <- if (lat_c >= 0) 32600 + utm_z else 32700 + utm_z
        data <- sf::st_transform(data, as.integer(epsg_utm))
        if (verbose) {
          cli::cli_alert_info("Automatically projected spatial data from geographic CRS to UTM (EPSG:{epsg_utm}).")
        }
      }
    } else {
      data <- sf::st_transform(data, crs)
    }
  }

  if (sf::st_is_longlat(data)) {
    cli::cli_abort(c(
      "The spatial data is in geographic coordinates (degrees, EPSG:4326).",
      "x" = "Length and speed calculations require a projected metric CRS (e.g. UTM).",
      "i" = "Please specify a projected metric CRS via {.arg crs} (e.g. {.code crs = 'auto'} or a UTM EPSG code)."
    ))
  }

  # Attribute filtering if columns exist
  cols <- tolower(names(data))
  
  # Filter road classes (motorway, trunk)
  class_col <- which(cols %in% c("class", "highway", "road_class"))
  if (length(class_col) > 0 && length(drop_classes) > 0) {
    cname <- names(data)[class_col[1]]
    val_class <- tolower(as.character(data[[cname]]))
    keep_mask <- !val_class %in% tolower(drop_classes)
    n_dropped <- sum(!keep_mask, na.rm = TRUE)
    if (n_dropped > 0 && verbose) {
      cli::cli_alert_info("Filtered out {n_dropped} non-walkable segments ({paste(drop_classes, collapse = ', ')}).")
    }
    data <- data[keep_mask, ]
  }

  # Filter subclasses if requested
  subclass_col <- which(cols %in% c("subclass", "subtype"))
  if (drop_subclasses && length(subclass_col) > 0) {
    sname <- names(data)[subclass_col[1]]
    val_subclass <- tolower(as.character(data[[sname]]))
    drop_subs <- c("sidewalk", "crosswalk", "cycle_crossing", "driveway", "parking_aisle")
    keep_sub_mask <- !val_subclass %in% drop_subs
    n_dropped_sub <- sum(!keep_sub_mask, na.rm = TRUE)
    if (n_dropped_sub > 0 && verbose) {
      cli::cli_alert_info("Filtered out {n_dropped_sub} duplicate/private subclasses.")
    }
    data <- data[keep_sub_mask, ]
  }

  # Cast geometries to simple LINESTRING
  if (nrow(data) == 0L) {
    cli::cli_abort("No street segments remain after attribute filtering.")
  }
  lines <- sf::st_cast(data, "LINESTRING", warn = FALSE)

  # Split linestrings at shared interior vertices (O(V), respects grade separation)
  if (isTRUE(split_shared_nodes) && nrow(lines) > 0L) {
    lines <- .split_shared_interior_nodes(lines)
  }

  # Optional topological repair (user decision)
  if (repair) {
    if (snap_tolerance_m > 0) {
      if (verbose) cli::cli_alert_info("Snapping endpoint gaps within {snap_tolerance_m} meters...")
      lines <- .snap_lines_indexed(lines, tolerance = snap_tolerance_m)
    }

    if (planarize) {
      if (verbose) cli::cli_alert_info("Planarizing intersections (respecting bridges/tunnels/layers)...")
      lines <- .planarize_ground_level(lines)
    }
  }

  # Extract coordinate vertices and endpoints
  coords <- sf::st_coordinates(lines)
  line_ids <- coords[, "L1"]

  first_idx <- which(!duplicated(line_ids))
  last_idx <- which(!duplicated(line_ids, fromLast = TRUE))

  start_pts <- coords[first_idx, c("X", "Y"), drop = FALSE]
  end_pts <- coords[last_idx, c("X", "Y"), drop = FALSE]

  # Compute physical lengths in meters
  lengths_m <- as.numeric(sf::st_length(lines))
  # Drop zero-length segments
  valid_geom <- is.finite(lengths_m) & (lengths_m > 0.01)
  if (!any(valid_geom)) {
    cli::cli_abort("No valid non-zero-length street segments remain.")
  }
  lines <- lines[valid_geom, ]
  lengths_m <- lengths_m[valid_geom]
  start_pts <- start_pts[valid_geom, , drop = FALSE]
  end_pts <- end_pts[valid_geom, , drop = FALSE]

  # Map nodes with 1mm tolerance
  start_str <- paste(round(start_pts[, 1], 3), round(start_pts[, 2], 3), sep = "_")
  end_str <- paste(round(end_pts[, 1], 3), round(end_pts[, 2], 3), sep = "_")

  unique_nodes <- unique(c(start_str, end_str))
  n_nodes <- length(unique_nodes)
  node_map <- stats::setNames(seq_along(unique_nodes) - 1L, unique_nodes)

  u <- unname(node_map[start_str])
  v <- unname(node_map[end_str])

  # Calculate travel times in seconds (constant or slope-directed Tobler/Higgins)
  speed_ms <- walk_speed_kmh / 3.6
  tt_res <- .compute_edge_travel_times(
    lines = lines,
    start_pts = start_pts,
    end_pts = end_pts,
    lengths_m = lengths_m,
    walk_speed_kmh = walk_speed_kmh,
    speed_fun = speed_fun,
    steps_factor = steps_factor,
    elevation = elevation
  )
  travel_times_s <- tt_res$wt_uv

  # Build CSRs with Rust:
  # - csr: collapsed (or directed) for routing/shortest path
  # - csr_reach: preserves parallel edges & self-loops for exact reachable length
  if (isTRUE(tt_res$directed)) {
    csr <- rust_build_directed_csr(
      n_nodes = as.integer(n_nodes),
      u = as.integer(u),
      v = as.integer(v),
      wt_uv = as.numeric(tt_res$wt_uv),
      wt_vu = as.numeric(tt_res$wt_vu),
      wl = as.numeric(lengths_m)
    )
    csr_reach <- csr
  } else {
    csr <- rust_build_csr(
      n_nodes = as.integer(n_nodes),
      u = as.integer(u),
      v = as.integer(v),
      wt = as.numeric(travel_times_s),
      wl = as.numeric(lengths_m)
    )
    csr_reach <- rust_build_csr_multigraph(
      n_nodes = as.integer(n_nodes),
      u = as.integer(u),
      v = as.integer(v),
      wt = as.numeric(travel_times_s),
      wl = as.numeric(lengths_m)
    )
  }

  comp_ids <- csr$comp
  giant_id <- csr$giant_comp_id

  # Parse node coordinates
  node_coord_mat <- do.call(rbind, strsplit(unique_nodes, "_"))
  node_coord_mat <- matrix(as.numeric(node_coord_mat), ncol = 2)

  nodes_geom <- sf::st_sfc(
    lapply(seq_len(nrow(node_coord_mat)), function(i) sf::st_point(node_coord_mat[i, ])),
    crs = sf::st_crs(data)
  )
  nodes_sf <- sf::st_sf(
    node_id = 0L:(n_nodes - 1L),
    component = comp_ids,
    is_giant = (comp_ids == giant_id),
    geometry = nodes_geom,
    crs = sf::st_crs(data)
  )

  # Attach graph indices to lines
  lines$from_node <- u
  lines$to_node <- v
  lines$length_m <- lengths_m
  lines$travel_time_s <- travel_times_s
  if (isTRUE(tt_res$directed)) {
    lines$travel_time_rev_s <- tt_res$wt_vu
  }

  # Optional intersection consolidation (merges nearby nodes into cluster centroids)
  if (repair && is.numeric(consolidate_tolerance_m) && length(consolidate_tolerance_m) == 1L &&
      is.finite(consolidate_tolerance_m) && consolidate_tolerance_m > 0) {
    if (verbose) cli::cli_alert_info("Consolidating intersections within {consolidate_tolerance_m} meters...")
    prox <- sf::st_is_within_distance(nodes_sf, nodes_sf, dist = consolidate_tolerance_m)
    lens <- lengths(prox)
    has_nb <- which(lens > 1L)
    if (length(has_nb) > 0L) {
      p_u <- rep(has_nb - 1L, lens[has_nb])
      p_v <- unlist(prox[has_nb], use.names = FALSE) - 1L
      keep_pair <- p_u < p_v
      if (any(keep_pair)) {
        prox_csr <- rust_build_csr(
          n_nodes = as.integer(n_nodes),
          u = as.integer(p_u[keep_pair]),
          v = as.integer(p_v[keep_pair]),
          wt = rep(1.0, sum(keep_pair)),
          wl = rep(1.0, sum(keep_pair))
        )
        clust_raw <- prox_csr$comp
        uniq_clust <- unique(clust_raw)
        clust_idx <- match(clust_raw, uniq_clust) - 1L # 0-indexed new node IDs

        # Compute cluster centroids
        cx <- tapply(node_coord_mat[, 1], clust_idx, mean)
        cy <- tapply(node_coord_mat[, 2], clust_idx, mean)
        new_coords <- cbind(as.numeric(cx), as.numeric(cy))
        n_nodes <- nrow(new_coords)

        u <- clust_idx[u + 1L]
        v <- clust_idx[v + 1L]
        non_self <- u != v
        lines <- lines[non_self, ]
        u <- u[non_self]
        v <- v[non_self]
        lines$from_node <- u
        lines$to_node <- v

        csr <- rust_build_csr(
          n_nodes = as.integer(n_nodes),
          u = as.integer(u),
          v = as.integer(v),
          wt = as.numeric(lines$travel_time_s),
          wl = as.numeric(lines$length_m)
        )
        comp_ids <- csr$comp
        giant_id <- csr$giant_comp_id

        nodes_geom <- sf::st_sfc(
          lapply(seq_len(n_nodes), function(i) sf::st_point(new_coords[i, ])),
          crs = sf::st_crs(data)
        )
        nodes_sf <- sf::st_sf(
          node_id = 0L:(n_nodes - 1L),
          component = comp_ids,
          is_giant = (comp_ids == giant_id),
          geometry = nodes_geom,
          crs = sf::st_crs(data)
        )
      }
    }
  }

  lines$is_giant <- (comp_ids[u + 1L] == giant_id) & (comp_ids[v + 1L] == giant_id)

  # Filter to largest component if requested, keeping nodes, edges, and CSR consistent
  if (keep_components == "largest" && any(!nodes_sf$is_giant)) {
    lines <- lines[lines$is_giant, ]
    giant_old_ids <- nodes_sf$node_id[nodes_sf$is_giant]
    id_remap <- stats::setNames(seq_along(giant_old_ids) - 1L, as.character(giant_old_ids))

    u_giant <- unname(id_remap[as.character(lines$from_node)])
    v_giant <- unname(id_remap[as.character(lines$to_node)])
    lines$from_node <- u_giant
    lines$to_node <- v_giant

    nodes_sf <- nodes_sf[nodes_sf$is_giant, ]
    nodes_sf$node_id <- seq_len(nrow(nodes_sf)) - 1L
    nodes_sf$component <- 0L
    nodes_sf$is_giant <- TRUE

    csr <- rust_build_csr(
      n_nodes = as.integer(nrow(nodes_sf)),
      u = as.integer(u_giant),
      v = as.integer(v_giant),
      wt = as.numeric(lines$travel_time_s),
      wl = as.numeric(lines$length_m)
    )
    csr_reach <- if (isTRUE(tt_res$directed)) {
      rust_build_directed_csr(
        n_nodes = as.integer(nrow(nodes_sf)),
        u = as.integer(u_giant),
        v = as.integer(v_giant),
        wt_uv = as.numeric(lines$travel_time_s),
        wt_vu = as.numeric(if ("travel_time_rev_s" %in% names(lines)) lines$travel_time_rev_s else lines$travel_time_s),
        wl = as.numeric(lines$length_m)
      )
    } else {
      rust_build_csr_multigraph(
        n_nodes = as.integer(nrow(nodes_sf)),
        u = as.integer(u_giant),
        v = as.integer(v_giant),
        wt = as.numeric(lines$travel_time_s),
        wl = as.numeric(lines$length_m)
      )
    }
    if (isTRUE(tt_res$directed)) csr <- csr_reach
    giant_id <- csr$giant_comp_id
    nodes_sf$component <- csr$comp
  }

  # Standardize active geometry column name to 'geometry'
  sf::st_geometry(lines) <- "geometry"

  res <- structure(
    list(
      nodes = nodes_sf,
      edges = lines,
      csr = csr,
      csr_reach = csr_reach,
      walk_speed_kmh = walk_speed_kmh,
      speed_ms = speed_ms,
      speed_fun = speed_fun,
      directed = isTRUE(tt_res$directed),
      giant_comp_id = giant_id,
      giant_size = csr$giant_comp_size,
      total_components = csr$total_components,
      crs = sf::st_crs(data)
    ),
    class = "walk_network"
  )

  if (verbose) {
    print(res)
  }

  res
}

#' Print Method for Walk Network
#'
#' @param x A `walk_network` object.
#' @param ... Additional arguments.
#' @return The `walk_network` object `x`, invisibly, after printing its summary.
#' @export
print.walk_network <- function(x, ...) {
  cli::cli_h1("Walkability Network")
  cli::cli_bullets(c(
    "v" = paste0("Total nodes: ", cli::col_blue(nrow(x$nodes)), " (Giant component: ", cli::col_green(x$giant_size), ")"),
    "v" = paste0("Total edges: ", cli::col_blue(nrow(x$edges)), " segments (", sprintf("%.1f km", sum(x$edges$length_m) / 1000), ")"),
    "v" = paste0("Walking speed: ", cli::col_cyan(sprintf("%.1f km/h", x$walk_speed_kmh)), " (", sprintf("%.2f m/s", x$speed_ms), ")"),
    "v" = paste0("Connected components: ", cli::col_yellow(x$total_components)),
    "v" = paste0("CRS: ", cli::col_magenta(sf::st_crs(x$nodes)$input))
  ))
  invisible(x)
}

# ------------------------------------------------------------------------------
# Internal Topology & Slope Speed Helpers
# ------------------------------------------------------------------------------

.split_shared_interior_nodes <- function(lines) {
  coords <- sf::st_coordinates(lines)
  if (nrow(coords) == 0L) return(lines)

  line_ids <- coords[, "L1"]
  vkeys <- paste(round(coords[, "X"], 3), round(coords[, "Y"], 3), sep = "_")

  # Count how many distinct lines contain each vertex key
  # A vertex shared by >= 2 lines that is interior to a line is a junction
  dup_same <- duplicated(paste(line_ids, vkeys, sep = "|"))
  vkeys_u <- vkeys[!dup_same]
  key_counts <- table(vkeys_u)
  shared_keys <- names(key_counts[key_counts >= 2L])
  if (length(shared_keys) == 0L) return(lines)

  is_first <- !duplicated(line_ids)
  is_last <- !duplicated(line_ids, fromLast = TRUE)
  is_interior_shared <- (!is_first) & (!is_last) & (vkeys %in% shared_keys)

  if (!any(is_interior_shared)) return(lines)

  lines_to_split <- unique(line_ids[is_interior_shared])
  split_flag <- seq_len(nrow(lines)) %in% lines_to_split

  kept_lines <- lines[!split_flag, ]
  attrs_df <- sf::st_drop_geometry(lines)
  has_attrs <- ncol(attrs_df) > 0L
  crs_obj <- sf::st_crs(lines)

  new_geoms <- list()
  new_attr_idx <- integer(0)

  for (lid in lines_to_split) {
    rows <- which(line_ids == lid)
    xy <- coords[rows, intersect(colnames(coords), c("X", "Y", "Z")), drop = FALSE]
    cuts <- which(is_interior_shared[rows])
    pts <- unique(c(1L, cuts, length(rows)))
    for (k in seq_len(length(pts) - 1L)) {
      seg <- xy[pts[k]:pts[k + 1L], , drop = FALSE]
      if (nrow(seg) >= 2L) {
        new_geoms[[length(new_geoms) + 1L]] <- sf::st_linestring(seg)
        new_attr_idx <- c(new_attr_idx, lid)
      }
    }
  }

  if (length(new_geoms) == 0L) return(lines)

  split_sfc <- sf::st_sfc(new_geoms, crs = crs_obj)
  if (has_attrs) {
    split_sf <- sf::st_sf(attrs_df[new_attr_idx, , drop = FALSE], geometry = split_sfc)
  } else {
    split_sf <- sf::st_sf(geometry = split_sfc)
  }
  sf::st_geometry(split_sf) <- attr(lines, "sf_column")
  if (nrow(kept_lines) > 0L) rbind(kept_lines, split_sf) else split_sf
}

.planarize_ground_level <- function(lines) {
  cols <- tolower(names(lines))
  is_sep <- rep(FALSE, nrow(lines))

  b_idx <- which(cols == "bridge")
  if (length(b_idx) > 0L) {
    bv <- tolower(as.character(lines[[names(lines)[b_idx[1]]]]))
    is_sep <- is_sep | (!is.na(bv) & bv %in% c("yes", "true", "1", "viaduct", "boardwalk"))
  }
  t_idx <- which(cols == "tunnel")
  if (length(t_idx) > 0L) {
    tv <- tolower(as.character(lines[[names(lines)[t_idx[1]]]]))
    is_sep <- is_sep | (!is.na(tv) & tv %in% c("yes", "true", "1", "building_passage"))
  }
  l_idx <- which(cols == "layer")
  if (length(l_idx) > 0L) {
    lv <- suppressWarnings(as.numeric(as.character(lines[[names(lines)[l_idx[1]]]])))
    is_sep <- is_sep | (!is.na(lv) & lv != 0)
  }

  ground_lines <- lines[!is_sep, ]
  sep_lines <- lines[is_sep, ]
  if (nrow(ground_lines) == 0L) return(lines)

  orig_attrs <- sf::st_drop_geometry(ground_lines)
  noded <- sf::st_node(sf::st_combine(sf::st_geometry(ground_lines)))
  noded_geom <- sf::st_cast(noded, "LINESTRING", warn = FALSE)
  if (ncol(orig_attrs) > 0L && length(noded_geom) > 0L) {
    mid_pts <- sf::st_line_sample(noded_geom, sample = 0.5)
    parent_idx <- sf::st_nearest_feature(mid_pts, ground_lines)
    ground_noded <- sf::st_sf(orig_attrs[parent_idx, , drop = FALSE], geometry = noded_geom)
  } else {
    ground_noded <- sf::st_as_sf(noded_geom)
  }
  sf::st_geometry(ground_noded) <- attr(lines, "sf_column")

  if (nrow(sep_lines) > 0L) rbind(ground_noded, sep_lines) else ground_noded
}

.snap_lines_indexed <- function(lines, tolerance) {
  n_lines <- nrow(lines)
  if (n_lines <= 1L || tolerance <= 0) return(lines)

  geom <- sf::st_geometry(lines)
  coords <- sf::st_coordinates(geom)
  if (nrow(coords) == 0L) return(lines)

  lids <- coords[, "L1"]
  first_idx <- which(!duplicated(lids))
  last_idx <- which(!duplicated(lids, fromLast = TRUE))

  # Identify candidate endpoint-to-line pairs within tolerance via GEOS STRtree
  end_xy <- rbind(coords[first_idx, c("X", "Y"), drop = FALSE],
                  coords[last_idx, c("X", "Y"), drop = FALSE])
  end_line_id <- c(seq_len(n_lines), seq_len(n_lines))
  end_sfc <- sf::st_sfc(
    lapply(seq_len(nrow(end_xy)), function(i) sf::st_point(end_xy[i, ])),
    crs = sf::st_crs(lines)
  )

  near_list <- sf::st_is_within_distance(end_sfc, geom, dist = tolerance)
  lines_to_snap <- unique(end_line_id[lengths(near_list) > 1L])
  if (length(lines_to_snap) == 0L) return(lines)

  line_nbs <- sf::st_is_within_distance(geom[lines_to_snap], geom, dist = tolerance)
  for (k in seq_along(lines_to_snap)) {
    i <- lines_to_snap[k]
    nbs <- setdiff(line_nbs[[k]], i)
    if (length(nbs) > 0L) {
      # Only snap if an endpoint of line i is still disconnected (> 0.001 m) from nbs
      pts_i <- sf::st_coordinates(geom[i])[, c("X", "Y"), drop = FALSE]
      ep_i <- sf::st_sfc(
        sf::st_point(pts_i[1, ]),
        sf::st_point(pts_i[nrow(pts_i), ]),
        crs = sf::st_crs(lines)
      )
      nb_union <- sf::st_union(geom[nbs])
      d_ep <- as.numeric(sf::st_distance(ep_i, nb_union))
      if (any(d_ep > 0.001 & d_ep <= tolerance)) {
        geom[i] <- sf::st_snap(geom[i], nb_union, tolerance = tolerance)
      }
    }
  }

  sf::st_geometry(lines) <- geom
  lines
}

.compute_edge_travel_times <- function(lines, start_pts, end_pts, lengths_m,
                                       walk_speed_kmh, speed_fun, steps_factor, elevation) {
  base_ms <- walk_speed_kmh / 3.6
  n_lines <- nrow(lines)
  edge_factor <- rep(1.0, n_lines)

  cols <- tolower(names(lines))
  hw_idx <- which(cols %in% c("highway", "class", "road_class"))
  if (length(hw_idx) > 0L && is.numeric(steps_factor) && is.finite(steps_factor) &&
      steps_factor > 0 && steps_factor <= 1) {
    hw_val <- tolower(as.character(lines[[names(lines)[hw_idx[1]]]]))
    edge_factor[!is.na(hw_val) & hw_val == "steps"] <- steps_factor
  }

  speed_scalar_from_grade <- function(g) {
    kmh <- if (speed_fun == "tobler") {
      6.0 * exp(-3.5 * abs(g + 0.05))
    } else {
      # Higgins (2021) GPS-calibrated urban pedestrian function (~4.4 km/h flat, peak at -3.3%)
      4.4 * exp(-3.5 * abs(g + 0.033)) / exp(-3.5 * 0.033)
    }
    pmin(2.5, pmax(0.3, kmh / 3.6))
  }

  if (speed_fun != "constant") {
    seg_coords <- NULL
    if (!is.null(elevation) && inherits(elevation, "SpatRaster") &&
        requireNamespace("terra", quietly = TRUE)) {
      # Subdivide long segments (<= 50 m) so hills/valleys within an edge are captured
      seg_geom <- sf::st_segmentize(sf::st_geometry(lines), dfMaxLength = 50)
      raw_c <- sf::st_coordinates(seg_geom)
      if (nrow(raw_c) > 0L) {
        v_vect <- terra::vect(raw_c[, c("X", "Y"), drop = FALSE], type = "points",
                              crs = sf::st_crs(lines)$wkt)
        z_vals <- as.numeric(terra::extract(elevation, v_vect)[, 2])
        seg_coords <- cbind(X = raw_c[, "X"], Y = raw_c[, "Y"], Z = z_vals, L1 = raw_c[, "L1"])
      }
    } else {
      raw_c <- sf::st_coordinates(lines)
      if ("Z" %in% colnames(raw_c)) {
        seg_coords <- raw_c[, c("X", "Y", "Z", "L1"), drop = FALSE]
      }
    }

    if (!is.null(seg_coords) && nrow(seg_coords) >= 2L && any(is.finite(seg_coords[, "Z"]))) {
      l1 <- seg_coords[, "L1"]
      same_line <- l1[-1L] == l1[-length(l1)]
      if (any(same_line)) {
        idx1 <- which(same_line)
        idx2 <- idx1 + 1L
        line_id_sub <- l1[idx1]

        dx <- seg_coords[idx2, "X"] - seg_coords[idx1, "X"]
        dy <- seg_coords[idx2, "Y"] - seg_coords[idx1, "Y"]
        ds_raw <- sqrt(dx * dx + dy * dy)
        dz <- seg_coords[idx2, "Z"] - seg_coords[idx1, "Z"]
        dz[!is.finite(dz)] <- 0.0

        # Scale planar sub-segment lengths to match exact sf::st_length(lines)
        sum_ds <- rowsum(ds_raw, line_id_sub, reorder = FALSE)
        parent_ids <- as.integer(rownames(sum_ds))
        scale_map <- rep(1.0, n_lines)
        pos_sum <- sum_ds[, 1] > 0
        scale_map[parent_ids[pos_sum]] <- lengths_m[parent_ids[pos_sum]] / sum_ds[pos_sum, 1]
        ds <- ds_raw * scale_map[line_id_sub]

        g_uv <- dz / pmax(0.5, ds)
        v_uv <- speed_scalar_from_grade(g_uv) * edge_factor[line_id_sub]
        v_vu <- speed_scalar_from_grade(-g_uv) * edge_factor[line_id_sub]

        t_uv_sub <- ds / v_uv
        t_vu_sub <- ds / v_vu

        wt_uv <- lengths_m / (base_ms * edge_factor)
        wt_vu <- wt_uv
        agg_uv <- rowsum(t_uv_sub, line_id_sub, reorder = FALSE)
        agg_vu <- rowsum(t_vu_sub, line_id_sub, reorder = FALSE)
        pids <- as.integer(rownames(agg_uv))
        wt_uv[pids] <- agg_uv[, 1]
        wt_vu[pids] <- agg_vu[, 1]

        return(list(wt_uv = wt_uv, wt_vu = wt_vu, directed = TRUE))
      }
    }
  }

  wt_flat <- lengths_m / (base_ms * edge_factor)
  list(wt_uv = wt_flat, wt_vu = wt_flat, directed = FALSE)
}
