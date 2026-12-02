# Análisis Avanzado de Redes Peatonales: Ruteo, Isócronas, Accesibilidad y Simulación

## Introducción

El paquete **`walkability`** ofrece un conjunto integral de herramientas
de alto rendimiento para el análisis cuantitativo de la movilidad
peatonal, la transitabilidad activa y la morfología del espacio urbano.

Respaldado por un núcleo computacional en **Rust** paralelizado a nivel
de hilos de CPU con `rayon`, `walkability` incorpora capacidades
analíticas avanzadas:

1.  **Ruteo peatonal individual y análisis de circuidad**
    (`walk_shortest_path`).
2.  **Generación de polígonos de isócronas y subredes alcanzables**
    (`walk_isochrone`).
3.  **Métricas morfológicas de intersecciones y conectividad urbana**
    (`walk_intersection_density`).
4.  **Accesibilidad a equipamientos urbanos (POIs), decaimiento y
    2SFCA** (`walk_compute_access`, `walk_score`).
5.  **Agregación espacial en mallas hexagonales y diagnóstico de efecto
    borde** (`walk_aggregate_grid`, `walk_flag_edge_effect`).
6.  **Simulación de intervenciones urbanas y análisis de escenarios**
    (`walk_scenario_close`, `walk_compare_scenarios`).
7.  **Interoperabilidad con grafos espaciales** (`as_sfnetwork`,
    `as_tidygraph`).

En esta viñeta demostraremos el uso de cada una de estas funciones
utilizando los conjuntos de datos reales de calles incluidos en el
paquete.

------------------------------------------------------------------------

## 1. Carga de Datos y Preparación de la Red

Cargamos la red vial del Centro Histórico de Cusco (`streets_cusco`),
proyectada en coordenadas métricas UTM Zona 19S (`EPSG:32719`):

``` r

library(walkability)
library(sf)
#> Linking to GEOS 3.14.1, GDAL 3.12.2, PROJ 9.7.1; sf_use_s2() is TRUE

# Cargar dataset real empaquetado
data(streets_cusco)

# Construir grafo peatonal limpio y estructurado
net <- walk_build_network(
  data = streets_cusco,
  walk_speed_kmh = 4.5,
  repair = TRUE,
  snap_tolerance_m = 5.0,
  keep_components = "largest",
  verbose = FALSE
)

print(net)
#> 
#> ── Walkability Network ─────────────────────────────────────────────────────────
#> ✔ Total nodes: 599 (Giant component: 599)
#> ✔ Total edges: 793 segments (42.0 km)
#> ✔ Walking speed: 4.5 km/h (1.25 m/s)
#> ✔ Connected components: 1
#> ✔ CRS: EPSG:32719
```

------------------------------------------------------------------------

## 2. Ruteo Peatonal Origen-Destino y Circuidad (`walk_shortest_path`)

La función
[`walk_shortest_path()`](https://paulesantos.github.io/walkability/reference/walk_shortest_path.md)
calcula el camino óptimo entre dos coordenadas geográficas o índices de
nodo. Utiliza una implementación de Dijkstra en Rust que reconstruye el
trayecto mediante un arreglo de predecesores `prev_node` y `prev_edge`,
devolviendo la geometría exacta de la ruta (`LINESTRING`), el tiempo de
viaje a velocidad de diseño peatonal y el ratio de circuidad:

``` math
\text{Circuidad} = \frac{\text{Distancia sobre la red (m)}}{\text{Distancia euclidiana en línea recta (m)}}
```

Un ratio cercano a $`1.0`$ indica un trayecto prácticamente rectilíneo,
mientras que valores superiores a $`1.3`$ reflejan desvíos obligados por
la trama urbana.

``` r

# Seleccionar dos puntos extremos dentro del componente conectado
nodos_principales <- net$nodes[net$nodes$is_giant, ]
coords <- st_coordinates(nodos_principales)

origen  <- coords[1, 1:2]
destino <- coords[50, 1:2]

ruta <- walk_shortest_path(net, from = origen, to = destino)
print(ruta)
#> 
#> ── Walkability Shortest Path ───────────────────────────────────────────────────
#> ✔ Origin Node: 0 -> Destination Node: 49
#> ✔ Nodes Visited: 30
#> • Walking Distance: 1410.0 m (1.41 km)
#> • Estimated Time: 19.0 min (1140 s)
#> • Route Circuity: 1.529
```

Podemos visualizar la ruta sobre la red vial usando el método S3
[`plot()`](https://rdrr.io/r/graphics/plot.default.html):

``` r

plot(ruta)
```

![](analisis-avanzado_files/figure-html/unnamed-chunk-4-1.png)

------------------------------------------------------------------------

## 3. Polígonos de Isócronas y Subredes Alcanzables (`walk_isochrone`)

Las isócronas peatonales delimitan el área y los tramos de calle que un
peatón puede recorrer partiendo de un punto determinado en un
presupuesto de tiempo (por ejemplo, 5 o 10 minutos).

[`walk_isochrone()`](https://paulesantos.github.io/walkability/reference/walk_isochrone.md)
extrae la subred peatonal alcanzable con **corte fraccional de aristas
perimetrales** (*partial-edge truncation*) y sintetiza los polígonos
envolventes mediante dos metodologías: \* `"concave"`: Envolvente
cóncava (*concave hull / alpha shape*) calculada con
[`sf::st_concave_hull()`](https://r-spatial.github.io/sf/reference/geos_unary.html).
\* `"buffer"`: Disolución de buffers aplicados a lo largo de los ejes de
calle transitables.

``` r

# Calcular isócrona a 5 minutos a pie desde el punto de origen
iso_5m <- walk_isochrone(net, origin = origen, time_min = 5.0, method = "concave")
print(iso_5m)
#> 
#> ── Walkability Isochrones ──────────────────────────────────────────────────────
#> ✔ Origin Node: 0
#> ✔ Enveloping Method: concave
#> ✔ Topology Type: Non-overlapping concentric rings (Disjoint)
#> ✔ Cutoffs Evaluated: 5 min
#> • [0 - 5 min] Reachable length: 2.54 km | Area: 0.11 km² | Edges: 45
```

Visualización del polígono de isócrona y de los tramos de red
alcanzables:

``` r

plot(iso_5m)
```

![](analisis-avanzado_files/figure-html/unnamed-chunk-6-1.png)

------------------------------------------------------------------------

## 4. Morfología Urbana y Tipología de Intersecciones (`walk_intersection_density`)

La caminabilidad de un barrio depende estrechamente de la conectividad
de su red de calles. Calles sin salida (*cul-de-sacs*) obstaculizan el
tránsito y obligan a rodeos, mientras que intersecciones en cuadrícula
de 4 o más direcciones multiplican las rutas alternativas.

[`walk_intersection_density()`](https://paulesantos.github.io/walkability/reference/walk_intersection_density.md)
analiza la valencia topológica de cada nodo de la red y reporta: \*
**Cul-de-sacs (grado 1):** Extremos ciegos y calles sin salida. \*
**Nodos de paso (grado 2):** Vértices intermedios de curvatura o
continuidad. \* **Intersecciones en T (grado 3):** Bifurcaciones de tres
direcciones. \* **Cruces ortogonales (grado 4+):** Cruces regulares en
cuadrícula. \* **Densidad de intersecciones:** Número de cruces
($`\ge 3`$ direcciones) por $`\text{km}^2`$. \* **Ratio de
Cul-de-sacs:** Proporción de extremos ciegos respecto al total de cruces
reales. \* **Ratio de Ortogonalidad:** Proporción de cruces de 4 o más
vías.

``` r

morfologia <- walk_intersection_density(net)
print(morfologia)
#> 
#> ── Walkability Network Morphology & Intersection Density ───────────────────────
#> ✔ Total Intersections (≥ 3-way): 345
#> ✔ Cul-de-sacs (Dead ends, 1-way): 124
#> ✔ 3-way Junctions (T-junctions): 234
#> ✔ 4-way+ Crossings (Grid nodes): 111
#> • Intersection Density: 147.7 / km² (Convex hull of network nodes)
#> • Cul-de-sac Ratio: 35.9 % of intersections
#> • Grid Orthogonality Ratio (4-way+ / Intersections): 32.2 %
#> • Mean Node Degree: 2.65
```

Visualización espacial de los tipos de cruce e intersecciones:

``` r

plot(morfologia)
```

![](analisis-avanzado_files/figure-html/unnamed-chunk-8-1.png)

------------------------------------------------------------------------

## 5. Accesibilidad Acumulativa a Equipamientos Urbanos (`walk_compute_access`)

En planificación urbana orientada a la proximidad (la «ciudad de los 15
minutos»), una métrica fundamental es cuántos equipamientos esenciales
(paradas de transporte, farmacias, colegios, centros de salud) son
alcanzables a pie desde cada esquina de la ciudad.

[`walk_compute_access()`](https://paulesantos.github.io/walkability/reference/walk_compute_access.md)
evalúa esta accesibilidad de forma multi-hilo en Rust para todos los
cruces de la red de manera simultánea:

``` r

# Simular 5 equipamientos urbanos (p. ej. paradas de transporte público o farmacias)
# ubicados en nodos de la red
set.seed(42)
pois_muestra <- nodos_principales[c(5, 25, 45, 65, 85), ]
pois_muestra$tipo <- c("Salud", "Educación", "Transporte", "Comercio", "Salud")

# Calcular accesibilidad acumulativa en 5 minutos a pie
acc <- walk_compute_access(
  network = net,
  pois = pois_muestra,
  time_min = 5.0,
  category_col = "tipo",
  verbose = FALSE
)

print(acc)
#> 
#> ── Walkability Cumulative POI Accessibility ────────────────────────────────────
#> ✔ Isochrone Threshold: 5.0 minutes
#> ✔ Facilities Evaluated: 5
#> ✔ Evaluated Junctions: 599
#> • [Salud] Avg reachable: 0.2 | Max: 1 | Reachability coverage: 24.5% of network
#> • [Educación] Avg reachable: 0.2 | Max: 1 | Reachability coverage: 16.2% of
#>   network
#> • [Transporte] Avg reachable: 0.0 | Max: 1 | Reachability coverage: 2.3% of
#>   network
#> • [Comercio] Avg reachable: 0.1 | Max: 1 | Reachability coverage: 8.3% of
#>   network
```

La tabla resultante `acc$nodes` incluye el conteo de equipamientos
alcanzables y el tiempo mínimo de acceso a pie por cada categoría
(`access_salud_count`, `access_educacion_count`, etc.):

``` r

cols_acc <- grep("^access_", names(acc$nodes), value = TRUE)
head(sf::st_drop_geometry(acc$nodes)[, c("node_id", head(cols_acc, 4))])
#>   node_id access_salud_count access_salud_min_time_min access_educaci_n_count
#> 1       0                  0                       NaN                      0
#> 2       1                  0                       NaN                      0
#> 3       2                  0                       NaN                      0
#> 4       3                  0                       NaN                      1
#> 5       4                  1                         0                      0
#> 6       5                  0                       NaN                      0
#>   access_educaci_n_min_time_min
#> 1                           NaN
#> 2                           NaN
#> 3                           NaN
#> 4                      3.968506
#> 5                           NaN
#> 6                           NaN
```

Visualización cartográfica del gradiente de accesibilidad:

``` r

plot(acc)
```

![](analisis-avanzado_files/figure-html/unnamed-chunk-11-1.png)

Además del conteo acumulativo,
[`walk_compute_access()`](https://paulesantos.github.io/walkability/reference/walk_compute_access.md)
soporta funciones de decaimiento por tiempo (`"exponential"`,
`"gaussian"`, `"linear"`, `"power"`), tiempo promedio a los `k_nearest`
equipamientos y el método de competencia oferta-demanda **2SFCA**
(`method = "2sfca"`). Por su parte,
[`walk_score()`](https://paulesantos.github.io/walkability/reference/walk_score.md)
sintetiza la accesibilidad multi-categoría con decaimiento y la
conectividad local en un puntaje compuesto de `0` a `100`, que puede
agregarse en celdas hexagonales con
[`walk_aggregate_grid()`](https://paulesantos.github.io/walkability/reference/walk_aggregate_grid.md):

``` r

# Índice compuesto de caminabilidad (0 - 100)
puntaje <- walk_score(
  network = net,
  pois = pois_muestra,
  category_col = "tipo",
  time_min = 10.0,
  decay = "exponential",
  verbose = FALSE
)
print(puntaje)
#> 
#> ── Walkability Composite Score (0-100) ─────────────────────────────────────────
#> ✔ Budget: 10.0 min | Decay: exponential
#> ✔ Evaluated Junctions: 599
#> • Mean Score: 22.1 / 100
#> • Median (IQR): 21.6 (17.0 - 28.1)
#> • Range: 3.8 - 38.4

# Agregación barrial en malla hexagonal de 250 m y detección de efecto borde
malla_hex <- walk_aggregate_grid(puntaje, cellsize_m = 250, hex = TRUE)
plot(malla_hex)
```

![](analisis-avanzado_files/figure-html/unnamed-chunk-12-1.png)

``` r


net_borde <- walk_flag_edge_effect(net, margin_m = 200)
table(net_borde$nodes$edge_effect)
#> 
#> FALSE  TRUE 
#>   515    84
```

------------------------------------------------------------------------

## 6. Simulación de Intervenciones Urbanas y Análisis de Escenarios

Los planificadores a menudo necesitan responder a preguntas como: *¿Qué
sucede con la transitabilidad si se peatonaliza un tramo vial?* o *¿Cuál
es el impacto en la red si se clausura una calle por obras o
emergencias?*

`walkability` permite modelar estos escenarios con
[`walk_scenario_close()`](https://paulesantos.github.io/walkability/reference/walk_scenario_close.md)
y comparar rigurosamente el impacto frente al escenario base mediante
[`walk_compare_scenarios()`](https://paulesantos.github.io/walkability/reference/walk_compare_scenarios.md):

``` r

# Simular el cierre de dos tramos viales (por ejemplo, para paseo peatonal o mantenimiento)
aristas_cierre <- c(5, 12)
net_proyecto <- walk_scenario_close(
  network = net,
  edge_indices = aristas_cierre,
  name = "Peatonalización Eje Central"
)

# Comparar ambos escenarios en un horizonte de 5 minutos
comparacion <- walk_compare_scenarios(
  base = net,
  scenario = net_proyecto,
  time_min = 5.0,
  verbose = FALSE
)

print(comparacion)
#> 
#> ── Walkability Scenario Comparison ─────────────────────────────────────────────
#> ℹ Evaluation budget: 5 minutes at 4.5 km/h
#>                      Metric   Base Scenario Delta
#>                 Total Edges 793.00   791.00 -2.00
#>         Network Length (km)  41.98    41.73 -0.25
#>       Giant Component Nodes 599.00   599.00  0.00
#>  Total Connected Components   1.00     1.00  0.00
#>             Mean Reach (km)   4.42     4.23 -0.19
#>              Max Reach (km)   9.61     9.12 -0.49
```

Visualización del impacto y deltas de accesibilidad entre ambos
escenarios:

``` r

plot(comparacion)
```

![](analisis-avanzado_files/figure-html/unnamed-chunk-14-1.png)

------------------------------------------------------------------------

## 7. Interoperabilidad con `sfnetworks` y `tidygraph`

Para integrar `walkability` con paquetes avanzados de análisis de redes
espaciales como `sfnetworks` y `tidygraph`:

``` r

# Conversión a objeto sfnetwork
if (requireNamespace("sfnetworks", quietly = TRUE)) {
  sfn <- as_sfnetwork(net)
  print(sfn)
}
#> # A sfnetwork with 599 nodes and 793 edges
#> #
#> # CRS:  EPSG:32719 
#> #
#> # An undirected multigraph with 1 component with spatially explicit edges
#> #
#> # Node data: 599 × 4 (active)
#>   node_id component is_giant           geometry
#>     <int>     <int> <lgl>           <POINT [m]>
#> 1       0       492 TRUE     (177744.5 8503236)
#> 2       1       492 TRUE     (178153.6 8503156)
#> 3       2       492 TRUE     (177925.3 8503817)
#> 4       3       492 TRUE     (177312.1 8503514)
#> 5       4       492 TRUE     (177602.4 8503557)
#> 6       5       492 TRUE       (177215 8503174)
#> # ℹ 593 more rows
#> #
#> # Edge data: 793 × 12
#>    from    to osm_id name  highway street_id                  geometry from_node
#>   <int> <int> <chr>  <chr> <chr>       <int>          <LINESTRING [m]>     <int>
#> 1     1   497 48197… Puen… tertia…         2 (177744.5 8503236, 17774…         0
#> 2     2   456 48198… Aven… primary         4 (178153.6 8503156, 17814…         1
#> 3     3   259 48198… Siet… reside…         5 (177925.3 8503817, 17792…         2
#> # ℹ 790 more rows
#> # ℹ 4 more variables: to_node <int>, length_m <dbl>, travel_time_s <dbl>,
#> #   is_giant <lgl>

# Conversión a objeto tidygraph tbl_graph
if (requireNamespace("tidygraph", quietly = TRUE)) {
  tg <- as_tidygraph(net)
  print(tg)
}
#> # A tbl_graph: 599 nodes and 793 edges
#> #
#> # An undirected multigraph with 1 component
#> #
#> # Node Data: 599 × 4 (active)
#>    node_id component is_giant           geometry
#>      <int>     <int> <lgl>           <POINT [m]>
#>  1       0       492 TRUE     (177744.5 8503236)
#>  2       1       492 TRUE     (178153.6 8503156)
#>  3       2       492 TRUE     (177925.3 8503817)
#>  4       3       492 TRUE     (177312.1 8503514)
#>  5       4       492 TRUE     (177602.4 8503557)
#>  6       5       492 TRUE       (177215 8503174)
#>  7       6       492 TRUE       (177258 8503614)
#>  8       7       492 TRUE     (177037.2 8503334)
#>  9       8       492 TRUE     (176986.9 8503578)
#> 10       9       492 TRUE     (176938.6 8503544)
#> # ℹ 589 more rows
#> #
#> # Edge Data: 793 × 12
#>    from    to osm_id name  highway street_id                  geometry from_node
#>   <int> <int> <chr>  <chr> <chr>       <int>          <LINESTRING [m]>     <int>
#> 1     1   497 48197… Puen… tertia…         2 (177744.5 8503236, 17774…         0
#> 2     2   456 48198… Aven… primary         4 (178153.6 8503156, 17814…         1
#> 3     3   259 48198… Siet… reside…         5 (177925.3 8503817, 17792…         2
#> # ℹ 790 more rows
#> # ℹ 4 more variables: to_node <int>, length_m <dbl>, travel_time_s <dbl>,
#> #   is_giant <lgl>
```

Esta interoperabilidad bidireccional permite utilizar algoritmos de
centralidad (`tidygraph`), flujo de tráfico y ruteo multimodal sobre la
red construida y optimizada por `walkability`.

------------------------------------------------------------------------

## Conclusión

El conjunto de módulos implementados en `walkability` proporciona un
ecosistema completo para el análisis de transitabilidad activa en
ciudades. Al combinar la velocidad nativa de **Rust** con la
flexibilidad analítica y cartográfica del ecosistema espacial de **R**,
el paquete permite evaluar desde trayectos puntuales hasta planes
maestros urbanos con precisión métrica y respaldo teórico.
