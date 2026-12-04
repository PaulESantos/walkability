# walkability 0.2.0

* Added slope-directed walking speeds (`speed_fun = c("constant", "tobler", "higgins")`) in `walk_build_network()` via `elevation` DEM (`terra::SpatRaster`) or 3D `Z` coordinates, plus `steps_factor` impedance for stairways and asymmetric directed CSR (`rust_build_directed_csr()`).
* Added multigraph CSR representation (`rust_build_csr_multigraph()`) so `walk_compute_reach()` preserves parallel edges and self-loops in reachable street length calculations.
* Improved `walk_build_network()` topology with automatic shared interior node splitting (`split_shared_nodes = TRUE`), grade-separated `bridge`/`tunnel`/`layer` protection during planarization, attribute preservation on noded segments, and nearby intersection consolidation (`consolidate_tolerance_m`).
* Extended `walk_compute_access()` with distance/time-decay functions (`"exponential"`, `"gaussian"`, `"linear"`, `"power"`), `k_nearest` mean travel times (`rust_compute_access_decay()`), off-network snap access cost, and Two-Step Floating Catchment Area (`method = "2sfca"`).
* Added `walk_score()` for composite `0-100` pedestrian walkability scoring combining decayed POI accessibility and local street connectivity.
* Added `walk_aggregate_grid()` for hexagonal and square spatial grid aggregation and `walk_flag_edge_effect()` to identify boundary-truncated peripheral nodes.
* Added `walk_download_pois()` for OpenStreetMap amenity retrieval and expanded `walk_download_osm()` with `buffer_m`, `foot`/`access` filtering, and `network_type = c("walk", "sidewalk")`.
* Replaced `igraph` dependency in `walk_betweenness()` and `walk_scenario_betweenness()` with a native multi-threaded Rust Brandes kernel (`rust_edge_betweenness()`) supporting radius cutoffs and origin/destination node weights.
* Upgraded `walk_build_network()` slope calculation to sample DEM elevations across subdivided sub-segments (`<= 50 m`) and multi-vertex `LINESTRING Z` profiles, and replaced global $O(E^2)$ `st_snap` with localized spatial-index snapping.
* Added exact fractional `LINESTRING` clipping along frontier edges in `walk_isochrone()`.
* Modularized interactive Shiny application internals into `R/app.R`, `R/app_i18n.R`, `R/app_ui.R`, `R/app_io.R`, and `R/app_server.R`, and added an English introductory vignette (`vignettes/getting-started.Rmd`).
* Fixed exact node-pair matching in `walk_isochrone()`, physical network distance tracking and RNG state restoration (`seed`) in `walk_compute_circuity()`, spatial-index undershoot lookup in `walk_diagnose_network()`, and unified English labels across `walk_betweenness()`.

# walkability 0.1.0

* Initial release of the `walkability` R package.
* Implemented multi-threaded Dijkstra kernel in Rust using `extendr` and `rayon` with exact partial-edge credits (`rust_build_csr()`, `rust_compute_reachable_length()`).
* Added `walk_diagnose_network()`, `walk_build_network()`, `walk_compute_reach()`, `walk_compute_circuity()`, `walk_shortest_path()`, `walk_isochrone()`, `walk_intersection_density()`, `walk_compute_access()`, `walk_betweenness()`, `walk_scenario_betweenness()`, `walk_scenario_close()`, and `walk_compare_scenarios()`.
* Added `walk_app()` interactive bilingual Shiny + MapLibre GL (`mapgl`) web application, `walk_plot_reach()`, `walk_plot_diagnosis()`, `theme_walkability()`, and `as_sfnetwork()` / `as_tidygraph()` interoperability.
