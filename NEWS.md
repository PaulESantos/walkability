# walkability 0.1.0

* Initial release of the `walkability` R package.
* Implemented multi-threaded Dijkstra kernels in Rust using `extendr` and `rayon` with exact partial-edge credits, multigraph length preservation (`rust_build_csr_multigraph()`), and asymmetric directed travel times (`rust_build_directed_csr()`).
* Added `walk_diagnose_network()` for non-destructive street network health inspections using spatial indexing (component connectivity, dead ends, and undershoot detection).
* Added `walk_build_network()` with shared interior node splitting (`split_shared_nodes`), grade-separated bridge/tunnel/layer protection during planarization, intersection consolidation (`consolidate_tolerance_m`), and optional slope-directed walking speeds (`speed_fun = c("constant", "tobler", "higgins")` with `elevation` DEM or `Z` coordinates and `steps_factor`).
* Added `walk_compute_reach()` and `walk_compute_circuity()` (with reproducible `seed`) for reachable walkable network length and actual route detour evaluation.
* Added `walk_shortest_path()` and `walk_isochrone()` (concave hulls, corridor buffers, and mutually disjoint concentric rings).
* Added `walk_intersection_density()`, `walk_aggregate_grid()` (hexagonal and square spatial grids), and `walk_flag_edge_effect()` for urban morphology and boundary truncation diagnostics.
* Added `walk_compute_access()` supporting cumulative opportunities, distance-decay functions (`"exponential"`, `"gaussian"`, `"linear"`, `"power"`), `k_nearest` mean travel times, off-network access cost, and Two-Step Floating Catchment Area (`method = "2sfca"`).
* Added `walk_score()` for composite `0-100` pedestrian walkability scoring combining decayed POI accessibility and local street connectivity.
* Added `walk_betweenness()`, `walk_scenario_betweenness()`, `walk_scenario_close()`, and `walk_compare_scenarios()` for bottleneck identification and pedestrianization scenario modeling.
* Added `walk_download_osm()` (with `buffer_m` and `network_type = c("walk", "sidewalk")`) and `walk_download_pois()` for automated OpenStreetMap acquisition.
* Added `walk_app()` interactive bilingual Shiny + MapLibre GL (`mapgl`) web application, `walk_plot_reach()`, `walk_plot_diagnosis()`, `theme_walkability()`, and `as_sfnetwork()` / `as_tidygraph()` interoperability.
