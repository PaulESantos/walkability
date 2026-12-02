# Changelog

## walkability 0.1.0

CRAN release: 2026-11-17

- Initial release of the `walkability` R package.
- Implemented multi-threaded Dijkstra kernels in Rust using `extendr`
  and `rayon` with exact partial-edge credits, multigraph length
  preservation
  ([`rust_build_csr_multigraph()`](https://paulesantos.github.io/walkability/reference/rust_build_csr_multigraph.md)),
  and asymmetric directed travel times
  ([`rust_build_directed_csr()`](https://paulesantos.github.io/walkability/reference/rust_build_directed_csr.md)).
- Added
  [`walk_diagnose_network()`](https://paulesantos.github.io/walkability/reference/walk_diagnose_network.md)
  for non-destructive street network health inspections using spatial
  indexing (component connectivity, dead ends, and undershoot
  detection).
- Added
  [`walk_build_network()`](https://paulesantos.github.io/walkability/reference/walk_build_network.md)
  with shared interior node splitting (`split_shared_nodes`),
  grade-separated bridge/tunnel/layer protection during planarization,
  intersection consolidation (`consolidate_tolerance_m`), and optional
  slope-directed walking speeds
  (`speed_fun = c("constant", "tobler", "higgins")` with `elevation` DEM
  or `Z` coordinates and `steps_factor`).
- Added
  [`walk_compute_reach()`](https://paulesantos.github.io/walkability/reference/walk_compute_reach.md)
  and
  [`walk_compute_circuity()`](https://paulesantos.github.io/walkability/reference/walk_compute_circuity.md)
  (with reproducible `seed`) for reachable walkable network length and
  actual route detour evaluation.
- Added
  [`walk_shortest_path()`](https://paulesantos.github.io/walkability/reference/walk_shortest_path.md)
  and
  [`walk_isochrone()`](https://paulesantos.github.io/walkability/reference/walk_isochrone.md)
  (concave hulls, corridor buffers, and mutually disjoint concentric
  rings).
- Added
  [`walk_intersection_density()`](https://paulesantos.github.io/walkability/reference/walk_intersection_density.md),
  [`walk_aggregate_grid()`](https://paulesantos.github.io/walkability/reference/walk_aggregate_grid.md)
  (hexagonal and square spatial grids), and
  [`walk_flag_edge_effect()`](https://paulesantos.github.io/walkability/reference/walk_flag_edge_effect.md)
  for urban morphology and boundary truncation diagnostics.
- Added
  [`walk_compute_access()`](https://paulesantos.github.io/walkability/reference/walk_compute_access.md)
  supporting cumulative opportunities, distance-decay functions
  (`"exponential"`, `"gaussian"`, `"linear"`, `"power"`), `k_nearest`
  mean travel times, off-network access cost, and Two-Step Floating
  Catchment Area (`method = "2sfca"`).
- Added
  [`walk_score()`](https://paulesantos.github.io/walkability/reference/walk_score.md)
  for composite `0-100` pedestrian walkability scoring combining decayed
  POI accessibility and local street connectivity.
- Added
  [`walk_betweenness()`](https://paulesantos.github.io/walkability/reference/walk_betweenness.md),
  [`walk_scenario_betweenness()`](https://paulesantos.github.io/walkability/reference/walk_scenario_betweenness.md),
  [`walk_scenario_close()`](https://paulesantos.github.io/walkability/reference/walk_scenario_close.md),
  and
  [`walk_compare_scenarios()`](https://paulesantos.github.io/walkability/reference/walk_compare_scenarios.md)
  for bottleneck identification and pedestrianization scenario modeling.
- Added
  [`walk_download_osm()`](https://paulesantos.github.io/walkability/reference/walk_download_osm.md)
  (with `buffer_m` and `network_type = c("walk", "sidewalk")`) and
  [`walk_download_pois()`](https://paulesantos.github.io/walkability/reference/walk_download_pois.md)
  for automated OpenStreetMap acquisition.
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
