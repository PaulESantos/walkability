# Changelog

## walkability 0.2.0

- Added slope-directed walking speeds
  (`speed_fun = c("constant", "tobler", "higgins")`) in
  [`walk_build_network()`](https://paulesantos.github.io/walkability/reference/walk_build_network.md)
  via `elevation` DEM
  ([`terra::SpatRaster`](https://rspatial.github.io/terra/reference/SpatRaster-class.html))
  or 3D `Z` coordinates, plus `steps_factor` impedance for stairways and
  asymmetric directed CSR
  ([`rust_build_directed_csr()`](https://paulesantos.github.io/walkability/reference/rust_build_directed_csr.md)).
- Added multigraph CSR representation
  ([`rust_build_csr_multigraph()`](https://paulesantos.github.io/walkability/reference/rust_build_csr_multigraph.md))
  so
  [`walk_compute_reach()`](https://paulesantos.github.io/walkability/reference/walk_compute_reach.md)
  preserves parallel edges and self-loops in reachable street length
  calculations.
- Improved
  [`walk_build_network()`](https://paulesantos.github.io/walkability/reference/walk_build_network.md)
  topology with automatic shared interior node splitting
  (`split_shared_nodes = TRUE`), grade-separated
  `bridge`/`tunnel`/`layer` protection during planarization, attribute
  preservation on noded segments, and nearby intersection consolidation
  (`consolidate_tolerance_m`).
- Extended
  [`walk_compute_access()`](https://paulesantos.github.io/walkability/reference/walk_compute_access.md)
  with distance/time-decay functions (`"exponential"`, `"gaussian"`,
  `"linear"`, `"power"`), `k_nearest` mean travel times
  ([`rust_compute_access_decay()`](https://paulesantos.github.io/walkability/reference/rust_compute_access_decay.md)),
  off-network snap access cost, and Two-Step Floating Catchment Area
  (`method = "2sfca"`).
- Added
  [`walk_score()`](https://paulesantos.github.io/walkability/reference/walk_score.md)
  for composite `0-100` pedestrian walkability scoring combining decayed
  POI accessibility and local street connectivity.
- Added
  [`walk_aggregate_grid()`](https://paulesantos.github.io/walkability/reference/walk_aggregate_grid.md)
  for hexagonal and square spatial grid aggregation and
  [`walk_flag_edge_effect()`](https://paulesantos.github.io/walkability/reference/walk_flag_edge_effect.md)
  to identify boundary-truncated peripheral nodes.
- Added
  [`walk_download_pois()`](https://paulesantos.github.io/walkability/reference/walk_download_pois.md)
  for OpenStreetMap amenity retrieval and expanded
  [`walk_download_osm()`](https://paulesantos.github.io/walkability/reference/walk_download_osm.md)
  with `buffer_m`, `foot`/`access` filtering, and
  `network_type = c("walk", "sidewalk")`.
- Replaced `igraph` dependency in
  [`walk_betweenness()`](https://paulesantos.github.io/walkability/reference/walk_betweenness.md)
  and
  [`walk_scenario_betweenness()`](https://paulesantos.github.io/walkability/reference/walk_scenario_betweenness.md)
  with a native multi-threaded Rust Brandes kernel
  ([`rust_edge_betweenness()`](https://paulesantos.github.io/walkability/reference/rust_edge_betweenness.md))
  supporting radius cutoffs and origin/destination node weights.
- Upgraded
  [`walk_build_network()`](https://paulesantos.github.io/walkability/reference/walk_build_network.md)
  slope calculation to sample DEM elevations across subdivided
  sub-segments (`<= 50 m`) and multi-vertex `LINESTRING Z` profiles, and
  replaced global $`O(E^2)`$`st_snap` with localized spatial-index
  snapping.
- Added exact fractional `LINESTRING` clipping along frontier edges in
  [`walk_isochrone()`](https://paulesantos.github.io/walkability/reference/walk_isochrone.md).
- Modularized interactive Shiny application internals into `R/app.R`,
  `R/app_i18n.R`, `R/app_ui.R`, `R/app_io.R`, and `R/app_server.R`, and
  added an English introductory vignette
  (`vignettes/getting-started.Rmd`).
- Fixed exact node-pair matching in
  [`walk_isochrone()`](https://paulesantos.github.io/walkability/reference/walk_isochrone.md),
  physical network distance tracking and RNG state restoration (`seed`)
  in
  [`walk_compute_circuity()`](https://paulesantos.github.io/walkability/reference/walk_compute_circuity.md),
  spatial-index undershoot lookup in
  [`walk_diagnose_network()`](https://paulesantos.github.io/walkability/reference/walk_diagnose_network.md),
  and unified English labels across
  [`walk_betweenness()`](https://paulesantos.github.io/walkability/reference/walk_betweenness.md).

## walkability 0.1.0

CRAN release: 2026-11-17

- Initial release of the `walkability` R package.
- Implemented multi-threaded Dijkstra kernel in Rust using `extendr` and
  `rayon` with exact partial-edge credits
  ([`rust_build_csr()`](https://paulesantos.github.io/walkability/reference/rust_build_csr.md),
  [`rust_compute_reachable_length()`](https://paulesantos.github.io/walkability/reference/rust_compute_reachable_length.md)).
- Added
  [`walk_diagnose_network()`](https://paulesantos.github.io/walkability/reference/walk_diagnose_network.md),
  [`walk_build_network()`](https://paulesantos.github.io/walkability/reference/walk_build_network.md),
  [`walk_compute_reach()`](https://paulesantos.github.io/walkability/reference/walk_compute_reach.md),
  [`walk_compute_circuity()`](https://paulesantos.github.io/walkability/reference/walk_compute_circuity.md),
  [`walk_shortest_path()`](https://paulesantos.github.io/walkability/reference/walk_shortest_path.md),
  [`walk_isochrone()`](https://paulesantos.github.io/walkability/reference/walk_isochrone.md),
  [`walk_intersection_density()`](https://paulesantos.github.io/walkability/reference/walk_intersection_density.md),
  [`walk_compute_access()`](https://paulesantos.github.io/walkability/reference/walk_compute_access.md),
  [`walk_betweenness()`](https://paulesantos.github.io/walkability/reference/walk_betweenness.md),
  [`walk_scenario_betweenness()`](https://paulesantos.github.io/walkability/reference/walk_scenario_betweenness.md),
  [`walk_scenario_close()`](https://paulesantos.github.io/walkability/reference/walk_scenario_close.md),
  and
  [`walk_compare_scenarios()`](https://paulesantos.github.io/walkability/reference/walk_compare_scenarios.md).
- Added
  [`walk_app()`](https://paulesantos.github.io/walkability/reference/walk_app.md)
  interactive bilingual Shiny + MapLibre GL (`mapgl`) web application,
  [`walk_plot_reach()`](https://paulesantos.github.io/walkability/reference/walk_plot_reach.md),
  [`walk_plot_diagnosis()`](https://paulesantos.github.io/walkability/reference/walk_plot_diagnosis.md),
  [`theme_walkability()`](https://paulesantos.github.io/walkability/reference/theme_walkability.md),
  and
  [`as_sfnetwork()`](https://paulesantos.github.io/walkability/reference/as_sfnetwork.md)
  /
  [`as_tidygraph()`](https://paulesantos.github.io/walkability/reference/as_tidygraph.md)
  interoperability.
