.load_spatial_network_from_upload <- function(user_file_df, crs_param = "auto", walk_speed_kmh = 4.5, repair = TRUE, planarize = FALSE, snap_tolerance_m = 0.0, keep_components = "all") {
  if (is.null(user_file_df) || nrow(user_file_df) == 0) return(NULL)

  work_dir <- tempfile(pattern = "walk_spatial_")
  dir.create(work_dir, recursive = TRUE)
  on.exit(unlink(work_dir, recursive = TRUE, force = TRUE), add = TRUE)

  # Copy uploaded files preserving original names
  for (i in seq_len(nrow(user_file_df))) {
    dest <- file.path(work_dir, user_file_df$name[i])
    file.copy(user_file_df$datapath[i], dest, overwrite = TRUE)
  }

  # Unzip any zip archives
  zip_files <- list.files(work_dir, pattern = "\\.zip$", ignore.case = TRUE, full.names = TRUE)
  if (length(zip_files) > 0) {
    for (zf in zip_files) {
      unzip_dir <- file.path(work_dir, "unzipped")
      dir.create(unzip_dir, recursive = TRUE, showWarnings = FALSE)
      utils::unzip(zf, exdir = unzip_dir, unzip = "internal")
    }
  }

  all_files <- list.files(work_dir, recursive = TRUE, full.names = TRUE)
  # Exclude macOS metadata files
  all_files <- all_files[!grepl("__MACOSX|/\\._|\\\\\\._", all_files)]

  shp_f <- all_files[grepl("\\.shp$", all_files, ignore.case = TRUE)]
  gpkg_f <- all_files[grepl("\\.gpkg$", all_files, ignore.case = TRUE)]
  geojson_f <- all_files[grepl("\\.(geojson|json)$", all_files, ignore.case = TRUE)]

  target_file <- NULL
  file_format <- NULL

  if (length(shp_f) > 0) {
    target_file <- shp_f[1]
    file_format <- "Shapefile (.shp)"
    raw_sf <- sf::st_read(target_file, quiet = TRUE)
  } else if (length(gpkg_f) > 0) {
    target_file <- gpkg_f[1]
    file_format <- "GeoPackage (.gpkg)"
    layers_info <- sf::st_layers(target_file)
    chosen_layer <- layers_info$name[1]
    if (length(layers_info$name) > 1) {
      line_idx <- which(grepl("line|street|road|edge|tramo|vial|calle|red", layers_info$name, ignore.case = TRUE))
      if (length(line_idx) > 0) {
        chosen_layer <- layers_info$name[line_idx[1]]
      } else {
        gtype_idx <- which(grepl("line", tolower(as.character(layers_info$geomtype %||% ""))))
        if (length(gtype_idx) > 0) chosen_layer <- layers_info$name[gtype_idx[1]]
      }
    }
    raw_sf <- sf::st_read(target_file, layer = chosen_layer, quiet = TRUE)
  } else if (length(geojson_f) > 0) {
    target_file <- geojson_f[1]
    file_format <- "GeoJSON (.geojson)"
    raw_sf <- sf::st_read(target_file, quiet = TRUE)
  } else {
    stop("No se detect\u00f3 ning\u00fan archivo espacial compatible (.shp, .gpkg, .geojson, .zip).")
  }

  # Ensure 2D (drop Z and M coordinates if present)
  raw_sf <- sf::st_zm(raw_sf, drop = TRUE, what = "ZM")

  # Filter linear geometries (LINESTRING, MULTILINESTRING)
  gtypes <- as.character(sf::st_geometry_type(raw_sf, by_geometry = TRUE))
  line_idx <- which(gtypes %in% c("LINESTRING", "MULTILINESTRING"))
  if (length(line_idx) > 0) {
    raw_sf <- raw_sf[line_idx, ]
  } else {
    raw_sf <- tryCatch(sf::st_collection_extract(raw_sf, "LINESTRING"), error = function(e) raw_sf[0, ])
  }

  if (nrow(raw_sf) == 0) {
    stop("El archivo no contiene geometr\u00edas lineales (calles o tramos) utilizables para la red.")
  }

  # CRS Handling & Metric Projection
  current_crs <- sf::st_crs(raw_sf)
  is_missing_crs <- is.na(current_crs) || is.null(current_crs$input)
  target_crs_code <- NULL

  crs_input_clean <- trimws(tolower(as.character(crs_param %||% "auto")))
  if (nzchar(crs_input_clean) && crs_input_clean != "auto") {
    num_code <- as.integer(gsub("[^0-9]", "", crs_input_clean))
    if (!is.na(num_code) && num_code > 0) {
      target_crs_code <- num_code
    }
  }

  crs_note <- ""
  if (is_missing_crs) {
    bb <- sf::st_bbox(raw_sf)
    if (bb["xmin"] >= -180 && bb["xmax"] <= 180 && bb["ymin"] >= -90 && bb["ymax"] <= 90) {
      sf::st_crs(raw_sf) <- 4326
      current_crs <- sf::st_crs(raw_sf)
      crs_note <- "CRS asumido WGS84"
    } else {
      if (is.null(target_crs_code)) target_crs_code <- 3857
      sf::st_crs(raw_sf) <- target_crs_code
      current_crs <- sf::st_crs(raw_sf)
      crs_note <- paste0("CRS asumido EPSG:", target_crs_code)
    }
  }

  if (sf::st_is_longlat(raw_sf)) {
    if (is.null(target_crs_code)) {
      wgs84_sf <- sf::st_transform(raw_sf, 4326)
      bb <- sf::st_bbox(wgs84_sf)
      lon_c <- (bb["xmin"] + bb["xmax"]) / 2
      lat_c <- (bb["ymin"] + bb["ymax"]) / 2
      utm_z <- floor((lon_c + 180) / 6) + 1
      target_crs_code <- if (lat_c >= 0) 32600 + utm_z else 32700 + utm_z
      crs_note <- sprintf("WGS84 proyectado autom\u00e1ticamente a UTM Zona %d%s (EPSG:%d)",
                          utm_z, if (lat_c >= 0) "N" else "S", target_crs_code)
    } else {
      crs_note <- sprintf("WGS84 proyectado a EPSG:%d", target_crs_code)
    }
    raw_sf <- sf::st_transform(raw_sf, as.integer(target_crs_code))
  } else if (!is.null(target_crs_code)) {
    raw_sf <- sf::st_transform(raw_sf, as.integer(target_crs_code))
    crs_note <- sprintf("Proyectado a EPSG:%d", target_crs_code)
  } else {
    crs_epsg <- sf::st_crs(raw_sf)$epsg
    crs_note <- if (!is.null(crs_epsg) && !is.na(crs_epsg)) sprintf("M\u00e9trico nativo (EPSG:%s)", crs_epsg) else "M\u00e9trico nativo"
  }

  net <- walk_build_network(
    data = raw_sf,
    walk_speed_kmh = walk_speed_kmh,
    repair = repair,
    planarize = planarize,
    snap_tolerance_m = snap_tolerance_m,
    keep_components = keep_components,
    drop_classes = character(0),
    verbose = FALSE
  )

  list(
    network = net,
    format = file_format,
    target_file = basename(target_file),
    raw_features = nrow(raw_sf),
    crs_note = crs_note,
    epsg = sf::st_crs(raw_sf)$epsg,
    planarize = planarize,
    snap_tolerance_m = snap_tolerance_m
  )
}

# ------------------------------------------------------------------------------
# Internal Server Definition (Bilingual support with real-time reactive updates)
# ------------------------------------------------------------------------------
