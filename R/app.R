#' Launch the Interactive Walkability Application
#'
#' Launches an interactive web application built with Shiny, `bslib`, and `mapgl`
#' (MapLibre GL JS) for visual exploration and quantitative analysis of urban
#' street networks.
#'
#' The application provides dedicated, fully documented workspaces for:
#' - **Pedestrian Reachability (10-min Reach):** Spatial gradient of walkable network length with partial-edge credits in Rust.
#' - **Multi-Threshold Isochrones:** Concentric, non-overlapping topological rings (e.g. 5, 10, 15 min) or cumulative hulls.
#' - **Point-to-Point Routing & Circuity:** Optimal shortest path, travel time, and detour ratio.
#' - **Network Morphology & Intersection Density:** Topological node valence classification (cul-de-sacs, 3-way, 4-way+).
#' - **Scenario Simulation:** Testing street closures and pedestrianization with before/after comparison.
#' - **Documentation & Code Generator:** Detailed methodology and reproducible R scripts.
#'
#' @param network Optional initial `walk_network` object. If `NULL` (default),
#'   the app allows selecting among the built-in model cities (Cusco, Lima, Arequipa)
#'   or uploading a custom street dataset.
#' @param host Character. The IPv4 address that the application should listen on (default `"127.0.0.1"`).
#' @param port Integer. The TCP port that the application should listen on. Default is randomly selected.
#' @param launch.browser Logical. Whether to open the application in the system's default browser (default `TRUE`).
#' @param lang Character string specifying the initial interface language:
#'   `"es"` for Spanish (default) or `"en"` for English. The user can also toggle
#'   the language interactively at runtime via the navbar selector.
#' @param ... Additional arguments passed to [shiny::runApp()].
#'
#' @return Runs the Shiny application (returns invisible `NULL`).
#' @name walk_app
#' @export
#'
#' @examples
#' if (interactive()) {
#' # Launch with default language (Spanish):
#' walk_app()
#'
#' # Launch in English:
#' walk_app(lang = "en")
#'
#' # Launch with a pre-built network:
#' utils::data(streets_cusco)
#' net <- walk_build_network(streets_cusco, verbose = FALSE)
#' walk_app(net, lang = "es")
#' }
walk_app <- function(network = NULL,
                     host = "127.0.0.1",
                     port = NULL,
                     launch.browser = TRUE,
                     lang = c("es", "en"),
                     ...) {
  lang <- match.arg(lang)
  if (!requireNamespace("shiny", quietly = TRUE)) {
    cli::cli_abort("The {.pkg shiny} package is required to launch the interactive app. Install with {.code install.packages('shiny')}.")
  }
  if (!requireNamespace("bslib", quietly = TRUE)) {
    cli::cli_abort("The {.pkg bslib} package is required to render the application interface. Install with {.code install.packages('bslib')}.")
  }
  if (!requireNamespace("mapgl", quietly = TRUE)) {
    cli::cli_abort("The {.pkg mapgl} package is required for MapLibre GPU vector rendering. Install with {.code install.packages('mapgl')}.")
  }

  app_ui <- .create_walk_app_ui(has_initial_net = !is.null(network), initial_lang = lang)
  app_server <- .create_walk_app_server(initial_network = network, initial_lang = lang)

  # Support uploading larger spatial files (e.g. up to 250 MB)
  old_opts <- options(shiny.maxRequestSize = 250 * 1024^2)
  on.exit(options(old_opts), add = TRUE)

  app <- shiny::shinyApp(ui = app_ui, server = app_server)
  shiny::runApp(app, host = host, port = port, launch.browser = launch.browser, ...)
}

