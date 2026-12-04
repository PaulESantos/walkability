test_that("walk_shortest_path computes exact route on synthetic network", {
  # Synthetic 2x2 grid
  coords_list <- list(
    matrix(c(0, 0, 100, 0), ncol = 2, byrow = TRUE),
    matrix(c(100, 0, 100, 100), ncol = 2, byrow = TRUE),
    matrix(c(100, 100, 0, 100), ncol = 2, byrow = TRUE),
    matrix(c(0, 100, 0, 0), ncol = 2, byrow = TRUE)
  )
  lines <- sf::st_sfc(lapply(coords_list, sf::st_linestring), crs = 32722)
  streets <- sf::st_as_sf(data.frame(id = 1:4), geometry = lines)
  net <- walk_build_network(streets, walk_speed_kmh = 4.5, verbose = FALSE)

  # Route from node (0,0) to node (100,100)
  path <- walk_shortest_path(net, from = c(0, 0), to = c(100, 100))
  expect_s3_class(path, "walk_path")
  expect_equal(path$distance_m, 200.0)
  expect_equal(path$time_s, 200.0 / (4.5 / 3.6), tolerance = 1e-4)
  expect_gt(path$circuity, 1.0)
  expect_equal(length(path$node_ids), 3L)

  # Same node
  path_self <- walk_shortest_path(net, from = c(0, 0), to = c(0, 0))
  expect_equal(path_self$distance_m, 0.0)
  expect_equal(path_self$circuity, 1.0)

  # Plot method
  p <- plot(path)
  expect_s3_class(p, "ggplot")
})

test_that("walk_isochrone creates valid polygons and reachable corridors", {
  coords_list <- list(
    matrix(c(0, 0, 100, 0), ncol = 2, byrow = TRUE),
    matrix(c(100, 0, 100, 100), ncol = 2, byrow = TRUE),
    matrix(c(100, 100, 0, 100), ncol = 2, byrow = TRUE),
    matrix(c(0, 100, 0, 0), ncol = 2, byrow = TRUE)
  )
  lines <- sf::st_sfc(lapply(coords_list, sf::st_linestring), crs = 32722)
  streets <- sf::st_as_sf(data.frame(id = 1:4), geometry = lines)
  net <- walk_build_network(streets, walk_speed_kmh = 4.5, verbose = FALSE)

  iso <- walk_isochrone(net, origin = c(0, 0), time_min = c(5, 10), method = "buffer", buffer_m = 20, rings = FALSE)
  expect_s3_class(iso, "walk_isochrone")
  expect_equal(nrow(iso$polygons), 2L)
  expect_true(all(iso$polygons$area_km2 > 0))
  expect_true(all(iso$polygons$network_length_km > 0))

  p <- plot(iso)
  expect_s3_class(p, "ggplot")
})

test_that("walk_intersection_density classifies cul-de-sacs and intersections correctly", {
  # T-junction network: (0,0)-(100,0) and (50,0)-(50,50)
  coords_list <- list(
    matrix(c(0, 0, 50, 0), ncol = 2, byrow = TRUE),
    matrix(c(50, 0, 100, 0), ncol = 2, byrow = TRUE),
    matrix(c(50, 0, 50, 50), ncol = 2, byrow = TRUE)
  )
  lines <- sf::st_sfc(lapply(coords_list, sf::st_linestring), crs = 32722)
  streets <- sf::st_as_sf(data.frame(id = 1:3), geometry = lines)
  net <- walk_build_network(streets, walk_speed_kmh = 4.5, verbose = FALSE)

  morph <- walk_intersection_density(net)
  expect_s3_class(morph, "walk_morphology")
  # 3 dead ends (cul-de-sacs) at (0,0), (100,0), (50,50)
  expect_equal(morph$summary$cul_de_sacs, 3L)
  # 1 3-way intersection at (50,0)
  expect_equal(morph$summary$three_way_junctions, 1L)
  expect_equal(morph$summary$intersections, 1L)
  expect_gt(morph$summary$mean_node_degree, 1.0)

  p <- plot(morph)
  expect_s3_class(p, "ggplot")
})

test_that("walk_compute_access evaluates multi-facility accessibility", {
  coords_list <- list(
    matrix(c(0, 0, 100, 0), ncol = 2, byrow = TRUE),
    matrix(c(100, 0, 100, 100), ncol = 2, byrow = TRUE),
    matrix(c(100, 100, 0, 100), ncol = 2, byrow = TRUE),
    matrix(c(0, 100, 0, 0), ncol = 2, byrow = TRUE)
  )
  lines <- sf::st_sfc(lapply(coords_list, sf::st_linestring), crs = 32722)
  streets <- sf::st_as_sf(data.frame(id = 1:4), geometry = lines)
  net <- walk_build_network(streets, walk_speed_kmh = 4.5, verbose = FALSE)

  # Synthetic POIs: 1 school at (100, 100) and 1 clinic at (0, 100)
  poi_pts <- sf::st_sfc(
    sf::st_point(c(100, 100)),
    sf::st_point(c(0, 100)),
    crs = 32722
  )
  pois <- sf::st_sf(
    amenity = c("school", "clinic"),
    geometry = poi_pts
  )

  acc <- walk_compute_access(net, pois = pois, time_min = 10, category_col = "amenity", verbose = FALSE)
  expect_s3_class(acc, "walk_access")
  expect_true("access_school_count" %in% names(acc$nodes))
  expect_true("access_clinic_count" %in% names(acc$nodes))

  # Every node can reach both facilities in 10 minutes (network is 400m perimeter, 10 min = 750m)
  expect_true(all(acc$nodes$access_school_count == 1.0))
  expect_true(all(acc$nodes$access_clinic_count == 1.0))

  p <- plot(acc, category = "school")
  expect_s3_class(p, "ggplot")
})

test_that("walk_scenario_close and walk_compare_scenarios model street pedestrianization", {
  coords_list <- list(
    matrix(c(0, 0, 100, 0), ncol = 2, byrow = TRUE),
    matrix(c(100, 0, 100, 100), ncol = 2, byrow = TRUE),
    matrix(c(100, 100, 0, 100), ncol = 2, byrow = TRUE),
    matrix(c(0, 100, 0, 0), ncol = 2, byrow = TRUE)
  )
  lines <- sf::st_sfc(lapply(coords_list, sf::st_linestring), crs = 32722)
  streets <- sf::st_as_sf(data.frame(id = 1:4), geometry = lines)
  net <- walk_build_network(streets, walk_speed_kmh = 4.5, verbose = FALSE)

  # Close edge 1
  cierre <- walk_scenario_close(net, edge_indices = 1L, name = "Cierre de calle 1")
  expect_s3_class(cierre, "walk_scenario")
  expect_equal(nrow(cierre$edges), 3L)
  expect_equal(nrow(cierre$closed_edges), 1L)

  # Compare base vs scenario
  comp <- walk_compare_scenarios(base = net, scenario = cierre, time_min = 5.0, verbose = FALSE)
  expect_s3_class(comp, "walk_comparison")
  expect_equal(comp$summary$Delta[1], -1) # 1 less edge
  expect_equal(comp$summary$Delta[2], -0.1) # 100m less

  p <- plot(comp)
  expect_s3_class(p, "ggplot")
})

test_that("walk_isochrone creates non-overlapping concentric rings with rings = TRUE", {
  data(streets_cusco)
  net <- walk_build_network(streets_cusco, verbose = FALSE)
  center <- sf::st_coordinates(net$nodes[net$nodes$is_giant, ])[1, 1:2]

  iso <- walk_isochrone(net, origin = center, time_min = c(5, 10), rings = TRUE)
  expect_s3_class(iso, "walk_isochrone")
  expect_equal(nrow(iso$polygons), 2L)
  expect_true(isTRUE(iso$rings))
  expect_true("interval" %in% names(iso$polygons))
  expect_true(!is.null(iso$cumulative_polygons))

  # Test topological non-overlap: intersection area between rings should be ~0
  inter <- sf::st_intersection(iso$polygons$geometry[1], iso$polygons$geometry[2])
  expect_lt(as.numeric(sf::st_area(inter)), 1e-3)
})

test_that("walk_app components initialize properly in Spanish and English", {
  skip_if_not_installed("shiny")
  skip_if_not_installed("bslib")
  skip_if_not_installed("mapgl")

  # 1. Default Spanish UI
  ui_es <- walkability:::.create_walk_app_ui(initial_lang = "es")
  expect_s3_class(ui_es, "shiny.tag.list")
  ui_es_str <- as.character(ui_es)

  expect_true(grepl("app_lang", ui_es_str))
  expect_true(grepl("dl_reach_sf", ui_es_str))
  expect_true(grepl("dl_iso_sf", ui_es_str))
  expect_true(grepl("dl_route_sf", ui_es_str))
  expect_true(grepl("dl_morph_sf", ui_es_str))
  expect_true(grepl("dl_scen_sf", ui_es_str))
  expect_true(grepl("dl_betweenness_base_sf", ui_es_str))
  expect_true(grepl("dl_betweenness_sim_sf", ui_es_str))
  expect_true(grepl("scen_view_mode", ui_es_str))
  expect_true(grepl("scen_snap_radius", ui_es_str))
  expect_true(grepl("Intermediaci.n: qu. mide", ui_es_str))
  expect_true(grepl("Alcance Peatonal", ui_es_str))
  expect_true(grepl("code_text_display", ui_es_str))

  # 2. English UI
  ui_en <- walkability:::.create_walk_app_ui(initial_lang = "en")
  expect_s3_class(ui_en, "shiny.tag.list")
  ui_en_str <- as.character(ui_en)

  expect_true(grepl("app_lang", ui_en_str))
  expect_true(grepl("Pedestrian Reach", ui_en_str))
  expect_true(grepl("Select Street Network:", ui_en_str))
  expect_true(grepl("Betweenness: What it Measures", ui_en_str))
  expect_true(grepl("Download Active Network", ui_en_str))

  # 3. Server functions
  server_es <- walkability:::.create_walk_app_server(initial_lang = "es")
  expect_true(is.function(server_es))

  server_en <- walkability:::.create_walk_app_server(initial_lang = "en")
  expect_true(is.function(server_en))

  utils::data(streets_cusco)
  net_test <- walk_build_network(streets_cusco, verbose = FALSE)
  srv_inst <- walkability:::.create_walk_app_server(net_test, initial_lang = "es")
  shiny::testServer(srv_inst, {
    session$flushReact()
    expect_match(output$reach_stat_mean, "^[0-9]+(\\.[0-9]+)?\\s*km$")
    expect_match(output$reach_stat_max, "^[0-9]+(\\.[0-9]+)?\\s*km$")
  })

  # 4. Helper dictionary
  expect_equal(walkability:::.app_i18n("tab_reach", "es"), "\U0001f6b6 Alcance Peatonal (Reach)")
  expect_equal(walkability:::.app_i18n("tab_reach", "en"), "\U0001f6b6 Pedestrian Reach")
})

test_that("walk_betweenness calculates edge centrality and respects parameters", {
  utils::data(streets_cusco)
  net <- walk_build_network(streets_cusco, verbose = FALSE)

  bw <- walk_betweenness(net)
  expect_s3_class(bw, "walk_betweenness")
  expect_true("betweenness" %in% names(bw$edges))
  expect_true("betweenness_norm" %in% names(bw$edges))
  expect_true("betweenness_pctl" %in% names(bw$edges))
  expect_true("bottleneck_class" %in% names(bw$edges))
  expect_gt(bw$summary$max_betweenness, 0)
  expect_equal(nrow(bw$edges), nrow(net$edges))

  # Test with search radius cutoff and O-D weights
  bw_cut <- walk_betweenness(
    net,
    radius_m = 500,
    origin_weights = rep(2.0, nrow(net$nodes)),
    dest_weights = rep(1.5, nrow(net$nodes))
  )
  expect_s3_class(bw_cut, "walk_betweenness")
  expect_true(bw_cut$summary$radius_m == 500)

  # Test with snap tolerance
  bw_snap <- walk_betweenness(net, snap_tolerance_m = 5.0)
  expect_s3_class(bw_snap, "walk_betweenness")
  expect_equal(bw_snap$summary$snap_tolerance_m, 5.0)
})

test_that("walk_scenario_betweenness evaluates closures and identifies diverted streets", {
  utils::data(streets_cusco)
  net <- walk_build_network(streets_cusco, verbose = FALSE)

  sim <- walk_scenario_betweenness(net, closed_edges = c(5, 10), verbose = FALSE)
  expect_s3_class(sim, "walk_scenario_betweenness")
  expect_equal(sim$summary$n_closed, 2)
  expect_true("delta_betweenness" %in% names(sim$edges))
  expect_true("is_closed" %in% names(sim$edges))
  expect_true(all(sim$edges$is_closed[c(5, 10)]))
  expect_equal(sim$edges$betweenness_sim[5], 0)
  expect_equal(sim$edges$betweenness_sim[10], 0)

  # Top diverted streets table
  expect_true(is.data.frame(sim$top_diverted))
  expect_gt(nrow(sim$top_diverted), 0)
  expect_true("Increase (Delta)" %in% names(sim$top_diverted))
})

test_that("walk_build_network with crs = 'auto' automatically projects geographic WGS84 data", {
  utils::data(streets_cusco)
  cusco_wgs84 <- sf::st_transform(streets_cusco, 4326)
  expect_true(sf::st_is_longlat(cusco_wgs84))

  # crs = 'auto' should project to metric UTM without error
  net_auto <- walk_build_network(cusco_wgs84, crs = "auto", repair = FALSE, verbose = FALSE)
  expect_s3_class(net_auto, "walk_network")
  expect_false(sf::st_is_longlat(net_auto$nodes))
  expect_equal(sf::st_crs(net_auto$nodes)$epsg, 32719)
})

test_that(".load_spatial_network_from_upload properly parses zipped shapefiles and geopackages", {
  utils::data(streets_cusco)
  cusco_wgs84 <- sf::st_transform(streets_cusco, 4326)

  # 1. Test GeoPackage in WGS84
  tmp_gpkg <- tempfile(fileext = ".gpkg")
  sf::st_write(cusco_wgs84, tmp_gpkg, quiet = TRUE)
  df_gpkg <- data.frame(
    name = basename(tmp_gpkg),
    size = file.size(tmp_gpkg),
    type = "application/geopackage+sqlite3",
    datapath = tmp_gpkg,
    stringsAsFactors = FALSE
  )
  res_gpkg <- walkability:::.load_spatial_network_from_upload(df_gpkg)
  expect_s3_class(res_gpkg$network, "walk_network")
  expect_equal(res_gpkg$format, "GeoPackage (.gpkg)")
  expect_false(sf::st_is_longlat(res_gpkg$network$nodes))

  # 2. Test Zipped Shapefile in WGS84
  tmp_shp_dir <- tempfile(pattern = "shp_test_")
  dir.create(tmp_shp_dir)
  sf::st_write(cusco_wgs84, file.path(tmp_shp_dir, "tramos.shp"), quiet = TRUE)
  tmp_zip <- tempfile(fileext = ".zip")
  old_wd <- setwd(tmp_shp_dir)
  utils::zip(tmp_zip, files = list.files(tmp_shp_dir))
  setwd(old_wd)

  df_zip <- data.frame(
    name = "tramos_red.zip",
    size = file.size(tmp_zip),
    type = "application/zip",
    datapath = tmp_zip,
    stringsAsFactors = FALSE
  )
  res_zip <- walkability:::.load_spatial_network_from_upload(df_zip)
  expect_s3_class(res_zip$network, "walk_network")
  expect_equal(res_zip$format, "Shapefile (.shp)")
  expect_false(sf::st_is_longlat(res_zip$network$nodes))

  # 3. Test repair with planarize and snap parameters forwarded
  res_repaired <- walkability:::.load_spatial_network_from_upload(
    df_gpkg,
    repair = TRUE,
    planarize = TRUE,
    snap_tolerance_m = 2.0
  )
  expect_s3_class(res_repaired$network, "walk_network")
  expect_true(res_repaired$planarize)
  expect_equal(res_repaired$snap_tolerance_m, 2.0)
})

test_that("walk_build_network keeps nodes, edges, and attributes consistent after repair/filtering", {
  # Disconnected network: 2x2 grid + 1 isolated segment
  coords_list <- list(
    matrix(c(0, 0, 100, 0), ncol = 2, byrow = TRUE),
    matrix(c(100, 0, 100, 100), ncol = 2, byrow = TRUE),
    matrix(c(100, 100, 0, 100), ncol = 2, byrow = TRUE),
    matrix(c(0, 100, 0, 0), ncol = 2, byrow = TRUE),
    matrix(c(500, 500, 600, 500), ncol = 2, byrow = TRUE)
  )
  lines <- sf::st_sfc(lapply(coords_list, sf::st_linestring), crs = 32722)
  streets <- sf::st_as_sf(data.frame(name = paste("Calle", 1:5)), geometry = lines)

  net <- walk_build_network(streets, keep_components = "largest", verbose = FALSE)
  expect_equal(nrow(net$nodes), 4L)
  expect_equal(nrow(net$edges), 4L)
  expect_true(all(net$nodes$is_giant))

  morph <- walk_intersection_density(net)
  expect_equal(sum(morph$nodes$degree == 0L), 0L)

  # Planarize preserves attributes
  cross_lines <- sf::st_sfc(
    sf::st_linestring(matrix(c(0, 50, 100, 50), ncol = 2, byrow = TRUE)),
    sf::st_linestring(matrix(c(50, 0, 50, 100), ncol = 2, byrow = TRUE)),
    crs = 32722
  )
  cross_sf <- sf::st_as_sf(data.frame(name = c("E-W", "N-S")), geometry = cross_lines)
  net_plan <- walk_build_network(cross_sf, repair = TRUE, planarize = TRUE, verbose = FALSE)
  expect_true("name" %in% names(net_plan$edges))
  expect_equal(nrow(net_plan$edges), 4L)
})

test_that("walk_compute_circuity uses actual network length regardless of walk_speed_kmh", {
  # L-shaped route: (0,0) -> (100,0) -> (100,100), length = 200m, euclid = 141.421m
  # Circuity = 200 / 141.421356 = sqrt(2) ~= 1.4142
  coords_list <- list(
    matrix(c(0, 0, 100, 0), ncol = 2, byrow = TRUE),
    matrix(c(100, 0, 100, 100), ncol = 2, byrow = TRUE)
  )
  lines <- sf::st_sfc(lapply(coords_list, sf::st_linestring), crs = 32722)
  streets <- sf::st_as_sf(data.frame(id = 1:2), geometry = lines)

  net_fast <- walk_build_network(streets, walk_speed_kmh = 9.0, verbose = FALSE)
  circ <- walk_compute_circuity(net_fast, sample_size = 3L, time_min = 10.0)
  expect_true(any(!is.na(circ$mean_circuity)))
  # Endpoint (0,0) -> (100,100) has exact circuity sqrt(2)
  expect_true(any(abs(circ$max_circuity - sqrt(2)) < 1e-3, na.rm = TRUE))
})

test_that("walk_compute_access supports decay, k_nearest, walk_score, and walk_aggregate_grid", {
  coords_list <- list(
    matrix(c(0, 0, 100, 0), ncol = 2, byrow = TRUE),
    matrix(c(100, 0, 100, 100), ncol = 2, byrow = TRUE),
    matrix(c(100, 100, 0, 100), ncol = 2, byrow = TRUE),
    matrix(c(0, 100, 0, 0), ncol = 2, byrow = TRUE)
  )
  lines <- sf::st_sfc(lapply(coords_list, sf::st_linestring), crs = 32722)
  streets <- sf::st_as_sf(data.frame(id = 1:4), geometry = lines)
  net <- walk_build_network(streets, walk_speed_kmh = 4.5, verbose = FALSE)

  poi_pts <- sf::st_sfc(
    sf::st_point(c(100, 100)),
    sf::st_point(c(0, 100)),
    sf::st_point(c(100, 0)),
    crs = 32722
  )
  pois <- sf::st_sf(
    category = c("food", "food", "parks"),
    geometry = poi_pts
  )

  acc_dec <- walk_compute_access(
    net,
    pois = pois,
    time_min = 10,
    category_col = "category",
    decay = "exponential",
    decay_param = 0.15,
    k_nearest = 2L,
    verbose = FALSE
  )
  expect_true("access_food_k_time_min" %in% names(acc_dec$nodes))
  expect_true(all(acc_dec$nodes$access_food_count <= 2.0))

  ws <- walk_score(net, pois = pois, category_col = "category", verbose = FALSE)
  expect_s3_class(ws, "walk_score")
  expect_true(all(ws$nodes$walk_score >= 0 & ws$nodes$walk_score <= 100))
  expect_s3_class(plot(ws), "ggplot")

  gr <- walk_aggregate_grid(ws, cellsize_m = 80, hex = TRUE)
  expect_s3_class(gr, "walk_grid")
  expect_gt(nrow(gr$grid), 0L)
  expect_true("mean_walk_score" %in% names(gr$grid))
  expect_s3_class(plot(gr), "ggplot")
})

test_that("walk_build_network consolidates nearby intersections when requested", {
  # Two close parallel junctions 5m apart
  coords_list <- list(
    matrix(c(0, 0, 100, 0), ncol = 2, byrow = TRUE),
    matrix(c(100, 0, 105, 0), ncol = 2, byrow = TRUE),
    matrix(c(105, 0, 105, 100), ncol = 2, byrow = TRUE)
  )
  lines <- sf::st_sfc(lapply(coords_list, sf::st_linestring), crs = 32722)
  streets <- sf::st_as_sf(data.frame(id = 1:3), geometry = lines)

  net_cons <- walk_build_network(
    streets,
    repair = TRUE,
    consolidate_tolerance_m = 10.0,
    verbose = FALSE
  )
  expect_equal(nrow(net_cons$nodes), 3L)
  expect_equal(nrow(net_cons$edges), 2L)
})

test_that("Shared interior OSM nodes are split and bridges are protected during planarize", {
  # Line 1 passes through (50,0) without being split; Line 2 starts at (50,0)
  l1 <- sf::st_linestring(matrix(c(0, 0, 50, 0, 100, 0), ncol = 2, byrow = TRUE))
  l2 <- sf::st_linestring(matrix(c(50, 0, 50, 50), ncol = 2, byrow = TRUE))
  sf_shared <- sf::st_sf(
    name = c("Main", "Side"),
    geometry = sf::st_sfc(l1, l2, crs = 32722)
  )
  net_split <- walk_build_network(sf_shared, repair = FALSE, split_shared_nodes = TRUE, verbose = FALSE)
  expect_equal(nrow(net_split$edges), 3L)
  expect_equal(nrow(net_split$nodes), 4L)

  # Bridge crossing ground street should NOT be planarized together
  g_line <- sf::st_linestring(matrix(c(0, 50, 100, 50), ncol = 2, byrow = TRUE))
  b_line <- sf::st_linestring(matrix(c(50, 0, 50, 100), ncol = 2, byrow = TRUE))
  sf_bridge <- sf::st_sf(
    bridge = c(NA, "yes"),
    geometry = sf::st_sfc(g_line, b_line, crs = 32722)
  )
  net_br <- walk_build_network(
    sf_bridge,
    repair = TRUE, planarize = TRUE,
    keep_components = "all", verbose = FALSE
  )
  expect_equal(nrow(net_br$edges), 2L)
  expect_equal(net_br$total_components, 2L)
})

test_that("Slope-directed Tobler/Higgins speed, 2SFCA, circuity seed, and edge_effect work", {
  # 3D LINESTRING Z: uphill from (0,0,0) to (100,0,20) (20% grade)
  l_up <- sf::st_linestring(matrix(c(0, 0, 0, 100, 0, 20), ncol = 3, byrow = TRUE))
  l_flat <- sf::st_linestring(matrix(c(100, 0, 20, 200, 0, 20), ncol = 3, byrow = TRUE))
  sf_3d <- sf::st_sf(id = 1:2, geometry = sf::st_sfc(l_up, l_flat, crs = 32722))

  net_tobler <- walk_build_network(sf_3d, speed_fun = "tobler", verbose = FALSE)
  expect_true(net_tobler$directed)
  expect_gt(net_tobler$edges$travel_time_s[1], net_tobler$edges$travel_time_rev_s[1])

  # 2SFCA + edge_effect + reproducible circuity seed
  pois <- sf::st_sf(
    capacity = c(10),
    geometry = sf::st_sfc(sf::st_point(c(100, 0)), crs = 32722)
  )
  acc_2sfca <- walk_compute_access(
    net_tobler,
    pois = pois, weight_col = "capacity",
    method = "2sfca", decay = "exponential", verbose = FALSE
  )
  expect_true(all(acc_2sfca$nodes$access_pois_count > 0))

  flagged <- walk_flag_edge_effect(net_tobler, margin_m = 20)
  expect_true("edge_effect" %in% names(flagged$nodes))
  expect_true(any(flagged$nodes$edge_effect))

  c1 <- walk_compute_circuity(net_tobler, sample_size = 2L, seed = 42L)
  c2 <- walk_compute_circuity(net_tobler, sample_size = 2L, seed = 42L)
  expect_equal(c1$node_id, c2$node_id)
})

test_that("Multi-vertex undulating 3D slope and exact frontier isochrone clipping work", {
  # Undulating segment: (0,0,0) -> (100,0,25) -> (200,0,0) has net dz = 0,
  # but steep 25% climb + 25% descent must take longer than flat 200m!
  l_und <- sf::st_linestring(matrix(c(0, 0, 0, 100, 0, 25, 200, 0, 0), ncol = 3, byrow = TRUE))
  l_flt <- sf::st_linestring(matrix(c(0, 0, 0, 200, 0, 0), ncol = 3, byrow = TRUE))
  net_und <- walk_build_network(sf::st_sf(id = 1, geometry = sf::st_sfc(l_und, crs = 32722)), speed_fun = "tobler", verbose = FALSE)
  net_flt <- walk_build_network(sf::st_sf(id = 1, geometry = sf::st_sfc(l_flt, crs = 32722)), speed_fun = "tobler", verbose = FALSE)
  expect_gt(net_und$edges$travel_time_s[1], net_flt$edges$travel_time_s[1])

  # Exact frontier clipping: 1000m road at 4.5 km/h (1.25 m/s -> 800s), 5-min (300s) walk = 375m clipped!
  l_long <- sf::st_linestring(matrix(c(0, 0, 1000, 0), ncol = 2, byrow = TRUE))
  net_long <- walk_build_network(sf::st_sf(id = 1, geometry = sf::st_sfc(l_long, crs = 32722)), walk_speed_kmh = 4.5, verbose = FALSE)
  expect_no_warning({
    iso_clip <- walk_isochrone(net_long, origin = 0L, time_min = 5.0, method = "buffer", buffer_m = 10)
    iso_multi <- walk_isochrone(net_long, origin = 0L, time_min = c(3.0, 5.0), method = "buffer", buffer_m = 10)
  })
  clipped_len <- as.numeric(sf::st_length(iso_clip$edges$geometry[1]))
  expect_equal(clipped_len, 375.0, tolerance = 1e-3)
  expect_equal(nrow(iso_multi$edges), 2L)

  # Exact Brandes betweenness on 4-node path 0-1-2-3: middle edge (1,2) carries 4 undirected pairs (0-2, 0-3, 1-2, 1-3)
  p_lines <- sf::st_sfc(
    sf::st_linestring(matrix(c(0, 0, 100, 0), 2, byrow = TRUE)),
    sf::st_linestring(matrix(c(100, 0, 200, 0), 2, byrow = TRUE)),
    sf::st_linestring(matrix(c(200, 0, 300, 0), 2, byrow = TRUE)),
    crs = 32722
  )
  net_p <- walk_build_network(sf::st_sf(id = 1:3, geometry = p_lines), verbose = FALSE)
  bw_p <- walk_betweenness(net_p)
  expect_equal(bw_p$edges$betweenness, c(3, 4, 3))
})
