.create_walk_app_server <- function(initial_network = NULL, initial_lang = "es") {
  if (is.null(initial_lang) || !initial_lang %in% c("es", "en")) initial_lang <- "es"

  function(input, output, session) {
    # Active language state holder
    current_lang <- shiny::reactiveVal(initial_lang)

    # 1. Reactive Network Management
    current_net <- shiny::reactiveVal(initial_network)
    network_meta <- shiny::reactiveVal(if (!is.null(initial_network)) list(
      format = "Red predefinida",
      target_file = "initial_network",
      crs_note = "M\u00e9trico proyectado",
      epsg = sf::st_crs(initial_network$nodes)$epsg
    ) else NULL)
    network_error <- shiny::reactiveVal(NULL)

    # Core reactive state holders across tabs
    reach_res <- shiny::reactiveVal(NULL)
    iso_origin_coords <- shiny::reactiveVal(NULL)
    iso_res <- shiny::reactiveVal(NULL)
    route_pt_a <- shiny::reactiveVal(NULL)
    route_pt_b <- shiny::reactiveVal(NULL)
    route_res <- shiny::reactiveVal(NULL)
    bw_base_res <- shiny::reactiveVal(NULL)
    bw_sim_res <- shiny::reactiveVal(NULL)
    scen_res <- shiny::reactiveVal(NULL)

    # Language Switch Observer: updates inputs and dispatches custom DOM message
    shiny::observeEvent(input$app_lang, {
      new_lang <- input$app_lang
      if (is.null(new_lang) || !new_lang %in% c("es", "en")) return()
      if (identical(new_lang, shiny::isolate(current_lang()))) return()
      current_lang(new_lang)

      # 1. Update Inputs
      shiny::updateSelectInput(
        session,
        "city_choice",
        label = .app_i18n("city_choice_label", new_lang),
        choices = stats::setNames(
          c("cusco", "lima", "arequipa", "custom"),
          c(
            .app_i18n("city_cusco", new_lang),
            .app_i18n("city_lima", new_lang),
            .app_i18n("city_arequipa", new_lang),
            .app_i18n("city_custom", new_lang)
          )
        ),
        selected = input$city_choice
      )

      shiny::updateTextInput(
        session,
        "custom_crs",
        label = .app_i18n("custom_crs_label", new_lang),
        placeholder = .app_i18n("custom_crs_placeholder", new_lang)
      )

      shiny::updateNumericInput(
        session,
        "param_speed",
        label = .app_i18n("param_speed_label", new_lang)
      )

      shiny::updateCheckboxInput(
        session,
        "param_repair",
        label = .app_i18n("param_repair_label", new_lang)
      )

      shiny::updateCheckboxInput(
        session,
        "param_planarize",
        label = .app_i18n("param_planarize_label", new_lang)
      )

      shiny::updateNumericInput(
        session,
        "param_snap_tol",
        label = .app_i18n("param_snap_tol_label", new_lang)
      )

      shiny::updateSelectInput(
        session,
        "param_components",
        label = .app_i18n("param_components_label", new_lang),
        choices = stats::setNames(
          c("all", "largest"),
          c(.app_i18n("comp_all", new_lang), .app_i18n("comp_largest", new_lang))
        ),
        selected = input$param_components
      )

      shiny::updateSliderInput(
        session,
        "reach_time_min",
        label = .app_i18n("reach_time_label", new_lang)
      )

      shiny::updateSelectInput(
        session,
        "iso_method",
        label = .app_i18n("iso_method_label", new_lang),
        choices = stats::setNames(
          c("concave", "buffer"),
          c(.app_i18n("iso_method_concave", new_lang), .app_i18n("iso_method_buffer", new_lang))
        ),
        selected = input$iso_method
      )

      shiny::updateCheckboxInput(
        session,
        "iso_rings",
        label = .app_i18n("iso_rings_label", new_lang)
      )

      shiny::updateRadioButtons(
        session,
        "route_mode",
        label = .app_i18n("route_mode_label", new_lang),
        choices = stats::setNames(
          c("origin", "dest"),
          c(.app_i18n("route_mode_origin", new_lang), .app_i18n("route_mode_dest", new_lang))
        ),
        selected = input$route_mode
      )

      shiny::updateCheckboxGroupInput(
        session,
        "morph_classes",
        label = .app_i18n("morph_classes_label", new_lang),
        choices = stats::setNames(
          c(1, 3, 4),
          c(
            .app_i18n("morph_class_1", new_lang),
            .app_i18n("morph_class_3", new_lang),
            .app_i18n("morph_class_4", new_lang)
          )
        ),
        selected = input$morph_classes
      )

      shiny::updateRadioButtons(
        session,
        "scen_view_mode",
        label = .app_i18n("scen_view_label", new_lang),
        choices = stats::setNames(
          c("base_bw", "sim_bw", "delta_bw"),
          c(
            .app_i18n("scen_view_base", new_lang),
            .app_i18n("scen_view_sim", new_lang),
            .app_i18n("scen_view_delta", new_lang)
          )
        ),
        selected = input$scen_view_mode
      )

      shiny::updateSliderInput(
        session,
        "scen_snap_radius",
        label = .app_i18n("scen_snap_label", new_lang)
      )

      shiny::updateSelectInput(
        session,
        "scen_analysis_radius",
        label = .app_i18n("scen_radius_label", new_lang),
        choices = stats::setNames(
          c("0", "400", "800", "1200"),
          c(
            .app_i18n("scen_rad_global", new_lang),
            .app_i18n("scen_rad_400", new_lang),
            .app_i18n("scen_rad_800", new_lang),
            .app_i18n("scen_rad_1200", new_lang)
          )
        ),
        selected = input$scen_analysis_radius
      )

      shiny::updateSliderInput(
        session,
        "scen_random_n",
        label = .app_i18n("scen_random_n_label", new_lang)
      )

      shiny::updateSelectInput(
        session,
        "code_module_filter",
        label = .app_i18n("code_filter_label", new_lang),
        choices = stats::setNames(
          c("all", "network", "reach", "iso", "route", "morph", "scen"),
          c(
            .app_i18n("code_filt_all", new_lang),
            .app_i18n("code_filt_net", new_lang),
            .app_i18n("code_filt_reach", new_lang),
            .app_i18n("code_filt_iso", new_lang),
            .app_i18n("code_filt_route", new_lang),
            .app_i18n("code_filt_morph", new_lang),
            .app_i18n("code_filt_scen", new_lang)
          )
        ),
        selected = input$code_module_filter
      )

      # 2. Push static DOM string replacements to custom JS handler
      session$sendCustomMessage("update-walkability-i18n", list(
        lang = new_lang,
        elements = list(
          i18n_nav_subtitle = .app_i18n("nav_subtitle", new_lang),
          i18n_tab_reach = .app_i18n("tab_reach", new_lang),
          i18n_tab_iso = .app_i18n("tab_iso", new_lang),
          i18n_tab_route = .app_i18n("tab_route", new_lang),
          i18n_tab_morph = .app_i18n("tab_morph", new_lang),
          i18n_tab_scen = .app_i18n("tab_scen", new_lang),
          i18n_tab_code = .app_i18n("tab_code", new_lang),

          i18n_sidebar_net_title = .app_i18n("sidebar_net_title", new_lang),
          i18n_user_file_label = .app_i18n("user_file_label", new_lang),
          i18n_custom_crs_help = .app_i18n("custom_crs_help", new_lang),
          i18n_param_snap_tol_help = .app_i18n("param_snap_tol_help", new_lang),
          i18n_dl_net_edges = .app_i18n("dl_net_edges_label", new_lang),
          i18n_btn_stop_app = .app_i18n("btn_stop_app", new_lang),
          i18n_sidebar_footer_rust = .app_i18n("sidebar_footer_rust", new_lang),
          i18n_sidebar_footer_mapgl = .app_i18n("sidebar_footer_mapgl", new_lang),

          i18n_sidebar_reach_title = .app_i18n("sidebar_reach_title", new_lang),
          i18n_btn_calc_reach = .app_i18n("btn_calc_reach", new_lang),
          i18n_dl_reach_sf = .app_i18n("dl_reach_sf", new_lang),
          i18n_box_reach_mean = .app_i18n("box_reach_mean", new_lang),
          i18n_box_reach_max = .app_i18n("box_reach_max", new_lang),
          i18n_card_reach_header = .app_i18n("card_reach_header", new_lang),
          i18n_reach_doc_title = .app_i18n("reach_doc_title", new_lang),
          i18n_reach_doc_content = .app_i18n("reach_doc_html", new_lang),

          i18n_sidebar_iso_title = .app_i18n("sidebar_iso_title", new_lang),
          i18n_iso_help_click = .app_i18n("iso_help_click", new_lang),
          i18n_btn_calc_iso = .app_i18n("btn_calc_iso", new_lang),
          i18n_dl_iso_sf = .app_i18n("dl_iso_sf", new_lang),
          i18n_card_iso_header = .app_i18n("card_iso_header", new_lang),
          i18n_accord_iso_table_title = .app_i18n("table_iso_bands_title", new_lang),
          i18n_accord_iso_doc_title = .app_i18n("iso_doc_title", new_lang),
          i18n_accord_iso_doc_content = .app_i18n("iso_doc_html", new_lang),

          i18n_sidebar_route_title = .app_i18n("sidebar_route_title", new_lang),
          i18n_btn_random_route = .app_i18n("btn_random_route", new_lang),
          i18n_btn_calc_route = .app_i18n("btn_calc_route", new_lang),
          i18n_dl_route_sf = .app_i18n("dl_route_sf", new_lang),
          i18n_box_route_dist = .app_i18n("box_route_dist", new_lang),
          i18n_box_route_time = .app_i18n("box_route_time", new_lang),
          i18n_box_route_circuity = .app_i18n("box_route_circuity", new_lang),
          i18n_card_route_header = .app_i18n("card_route_header", new_lang),
          i18n_accord_route_doc_title = .app_i18n("route_doc_title", new_lang),
          i18n_accord_route_doc_content = .app_i18n("route_doc_html", new_lang),

          i18n_sidebar_morph_title = .app_i18n("sidebar_morph_title", new_lang),
          i18n_morph_legend_box = .app_i18n("morph_legend_html", new_lang),
          i18n_dl_morph_sf = .app_i18n("dl_morph_sf", new_lang),
          i18n_box_morph_density = .app_i18n("box_morph_density", new_lang),
          i18n_box_morph_culdesac = .app_i18n("box_morph_culdesac", new_lang),
          i18n_box_morph_ortho = .app_i18n("box_morph_ortho", new_lang),
          i18n_card_morph_header = .app_i18n("card_morph_header", new_lang),
          i18n_accord_morph_doc_title = .app_i18n("morph_doc_title", new_lang),
          i18n_accord_morph_doc_content = .app_i18n("morph_doc_html", new_lang),

          i18n_sidebar_scen_title = .app_i18n("sidebar_scen_title", new_lang),
          i18n_scen_snap_help = .app_i18n("scen_snap_help", new_lang),
          i18n_btn_recalc_bw_base = .app_i18n("btn_recalc_bw_base", new_lang),
          i18n_scen_edge_instruction = .app_i18n("scen_edge_instruction", new_lang),
          i18n_btn_clear_scen = .app_i18n("btn_clear_scen", new_lang),
          i18n_btn_sample_random = .app_i18n("btn_sample_random", new_lang),
          i18n_btn_pick_top_bottleneck = .app_i18n("btn_pick_top_bottleneck", new_lang),
          i18n_btn_sim_scenario = .app_i18n("btn_sim_scenario", new_lang),
          i18n_dl_bw_base_sf = .app_i18n("dl_bw_base_sf", new_lang),
          i18n_dl_bw_sim_sf = .app_i18n("dl_bw_sim_sf", new_lang),
          i18n_dl_scen_sf = .app_i18n("dl_scen_sf", new_lang),
          i18n_box_scen_bottleneck = .app_i18n("box_scen_bottleneck", new_lang),
          i18n_box_scen_diverted = .app_i18n("box_scen_diverted", new_lang),
          i18n_box_scen_closed_len = .app_i18n("box_scen_closed_len", new_lang),
          i18n_box_scen_mean_bw = .app_i18n("box_scen_mean_bw", new_lang),
          i18n_card_scen_header = .app_i18n("card_scen_header", new_lang),
          i18n_accord_scen_table_top_title = .app_i18n("table_diverted_title", new_lang),
          i18n_accord_scen_table_closed_title = .app_i18n("table_closed_title", new_lang),
          i18n_accord_scen_doc_title = .app_i18n("scen_doc_title", new_lang),
          i18n_accord_scen_doc_content = .app_i18n("scen_doc_html", new_lang),

          i18n_tab_code_title = paste0("<strong>", .app_i18n("tab_code_header", new_lang), "</strong>"),
          i18n_tab_code_sync = paste0(" ", .app_i18n("tab_code_sync", new_lang)),
          i18n_btn_copy_code = .app_i18n("btn_copy_code", new_lang),
          i18n_dl_code_script = .app_i18n("dl_code_script", new_lang),
          i18n_code_info_text = .app_i18n("code_info_text", new_lang)
        )
      ))
    }, ignoreInit = TRUE)

    shiny::observe({
      city <- input$city_choice %||% "cusco"
      if (city == "custom") {
        if (is.null(input$user_file)) {
          network_error(NULL)
          return()
        }

        shiny::withProgress(message = if (current_lang() == "en") "Loading custom spatial dataset..." else "Cargando archivo espacial...", value = 0.2, {
          tryCatch({
            res <- .load_spatial_network_from_upload(
              user_file_df = input$user_file,
              crs_param = input$custom_crs,
              walk_speed_kmh = input$param_speed %||% 4.5,
              repair = isTRUE(input$param_repair),
              planarize = isTRUE(input$param_planarize %||% TRUE),
              snap_tolerance_m = as.numeric(input$param_snap_tol %||% 2.0),
              keep_components = input$param_components %||% "all"
            )
            shiny::incProgress(0.7, detail = if (current_lang() == "en") "Done" else "Listo")
            current_net(res$network)
            network_meta(res)
            network_error(NULL)
          }, error = function(e) {
            network_error(e$message)
            current_net(NULL)
            network_meta(NULL)
          })
        })
      } else {
        # Datasets empaquetados
        spd <- input$param_speed %||% 4.5
        rep <- isTRUE(input$param_repair)
        plan <- isTRUE(input$param_planarize %||% TRUE)
        snap_tol <- as.numeric(input$param_snap_tol %||% 2.0)
        comps <- input$param_components %||% "all"

        raw_data <- switch(city,
          "cusco" = streets_cusco,
          "lima" = streets_lima,
          "arequipa" = streets_arequipa,
          streets_cusco
        )

        net <- walk_build_network(
          data = raw_data,
          walk_speed_kmh = spd,
          repair = rep,
          planarize = plan,
          snap_tolerance_m = snap_tol,
          keep_components = comps,
          drop_classes = character(0),
          verbose = FALSE
        )

        current_net(net)
        network_meta(list(
          format = "Dataset integrado",
          target_file = paste0("streets_", city),
          raw_features = nrow(raw_data),
          crs_note = sprintf("EPSG:%s", sf::st_crs(raw_data)$epsg),
          epsg = sf::st_crs(raw_data)$epsg,
          planarize = plan,
          snap_tolerance_m = snap_tol
        ))
        network_error(NULL)
      }
    }) |> shiny::bindEvent(
      input$city_choice,
      input$user_file,
      input$custom_crs,
      input$param_speed,
      input$param_repair,
      input$param_planarize,
      input$param_snap_tol,
      input$param_components,
      ignoreInit = FALSE
    )

    # Reset reactive states on network load
    shiny::observeEvent(current_net(), {
      reach_res(NULL)
      iso_origin_coords(NULL)
      iso_res(NULL)
      route_pt_a(NULL)
      route_pt_b(NULL)
      route_res(NULL)
      bw_sim_res(NULL)
      scen_res(NULL)
      shiny::updateSelectizeInput(session, "scen_edge_select", choices = NULL, selected = character(0))
    }, ignoreInit = TRUE)

    # Active WGS84 edges for MapLibre rendering
    net_edges_4326 <- shiny::reactive({
      net <- current_net()
      shiny::req(net)
      sf::st_transform(net$edges, 4326)
    })

    # Network status badge in sidebar
    # Network status badge in sidebar (Structured telemetry card)
    output$network_status_badge <- shiny::renderUI({
      err <- network_error()
      is_en <- current_lang() == "en"

      if (!is.null(err)) {
        return(shiny::tags$div(
          class = "walk-network-card walk-network-card-danger",
          shiny::tags$div(
            class = "d-flex align-items-center gap-2 mb-1",
            shiny::tags$span(class = "walk-status-dot walk-status-dot-danger"),
            shiny::tags$strong(class = "text-danger", if (is_en) "Network loading error" else "Error al cargar red")
          ),
          shiny::tags$div(class = "small text-danger mb-1", err),
          shiny::tags$div(
            class = "text-muted",
            style = "font-size: 0.74rem; line-height: 1.35;",
            if (is_en) {
              "Ensure the ZIP archive contains a .shp (with .dbf and .shx), or is a GeoPackage (.gpkg) with line geometries."
            } else {
              "Aseg\u00farate de que el archivo ZIP contenga un .shp (con .dbf y .shx), o sea un GeoPackage (.gpkg) con geometr\u00edas lineales."
            }
          )
        ))
      }

      if ((input$city_choice %||% "") == "custom" && is.null(input$user_file)) {
        return(shiny::tags$div(
          class = "walk-network-card walk-network-card-warning",
          shiny::tags$div(
            class = "d-flex align-items-center gap-2 mb-1",
            shiny::tags$span(class = "walk-status-dot walk-status-dot-warning"),
            shiny::tags$strong(style = "color: var(--geo-amber);", if (is_en) "Awaiting spatial file" else "Esperando archivo")
          ),
          shiny::tags$div(
            class = "text-muted",
            style = "font-size: 0.76rem; line-height: 1.35;",
            if (is_en) "Upload your GeoPackage (.gpkg), Shapefile (.zip), or GeoJSON from the sidebar." else "Sube tu GeoPackage (.gpkg), Shapefile (.zip) o GeoJSON en el panel lateral."
          )
        ))
      }

      net <- current_net()
      if (is.null(net)) return(NULL)

      meta <- network_meta()
      epsg_val <- if (!is.null(meta$epsg) && !is.na(meta$epsg)) paste0("EPSG:", meta$epsg) else (meta$crs_note %||% "Proyectado")

      raw_n <- meta$raw_features
      curr_n <- nrow(net$edges)
      n_omitted <- if (!is.null(raw_n) && raw_n > curr_n) raw_n - curr_n else 0
      tot_len_km <- sum(net$edges$length_m, na.rm = TRUE) / 1000

      comp_badge <- if (!is.null(net$total_components) && net$total_components > 1) {
        if (n_omitted > 0) {
          if (is_en) sprintf("%d isolated segments excluded", n_omitted) else sprintf("%d tramos aislados excluidos", n_omitted)
        } else {
          if (is_en) sprintf("%d connected components", net$total_components) else sprintf("%d componentes conexas", net$total_components)
        }
      } else {
        if (is_en) "1 connected component" else "1 componente conexa"
      }

      shiny::tags$div(
        class = "walk-network-card walk-network-card-active",
        shiny::tags$div(
          class = "walk-network-card-header",
          shiny::tags$div(
            class = "d-flex align-items-center gap-2",
            shiny::tags$span(class = "walk-status-dot walk-status-dot-active"),
            shiny::tags$span(class = "walk-network-card-title", if (is_en) "Active Network" else "Red Cargada")
          ),
          shiny::tags$span(class = "walk-badge-crs", epsg_val)
        ),
        shiny::tags$div(
          class = "walk-network-metrics-grid",
          shiny::tags$div(
            class = "walk-metric-cell",
            shiny::tags$div(class = "walk-metric-num", format(nrow(net$nodes), big.mark = ",")),
            shiny::tags$div(class = "walk-metric-lbl", if (is_en) "Nodes" else "Nodos")
          ),
          shiny::tags$div(
            class = "walk-metric-cell",
            shiny::tags$div(class = "walk-metric-num", format(curr_n, big.mark = ",")),
            shiny::tags$div(class = "walk-metric-lbl", if (is_en) "Edges" else "Tramos")
          ),
          shiny::tags$div(
            class = "walk-metric-cell",
            shiny::tags$div(class = "walk-metric-num", sprintf("%.1f km", tot_len_km)),
            shiny::tags$div(class = "walk-metric-lbl", if (is_en) "Length" else "Longitud")
          )
        ),
        shiny::tags$div(
          class = "walk-network-card-footer",
          shiny::icon("circle-nodes", class = "me-1 text-muted"),
          shiny::tags$span(comp_badge)
        )
      )
    })

    shiny::observeEvent(input$btn_stop_app, {
      shiny::stopApp()
    }, ignoreInit = TRUE)

    output$dl_net_edges <- shiny::downloadHandler(
      filename = function() {
        paste0("red_activa_walkability_", input$city_choice, "_", format(Sys.time(), "%Y%m%d_%H%M%S"), ".geojson")
      },
      content = function(file) {
        edges_wgs <- net_edges_4326()
        shiny::req(edges_wgs)
        sf::st_write(edges_wgs, file, driver = "GeoJSON", delete_dsn = TRUE, quiet = TRUE)
      }
    )

    # -------------------------------------------------------------
    # 2. PESTANA: ALCANCE PEATONAL (REACH)
    # -------------------------------------------------------------
    shiny::observe({
      net <- current_net()
      shiny::req(net)
      t_val <- as.numeric(input$reach_time_min %||% 10)
      r <- walk_compute_reach(net, time_min = t_val)
      reach_res(r)
    }) |> shiny::bindEvent(input$btn_calc_reach, current_net(), ignoreInit = FALSE)

    output$dl_reach_sf <- shiny::downloadHandler(
      filename = function() {
        paste0("alcance_peatonal_", input$reach_time_min, "min_", format(Sys.time(), "%Y%m%d_%H%M%S"), ".geojson")
      },
      content = function(file) {
        r <- reach_res()
        if (is.null(r)) {
          shiny::showNotification(.app_i18n("notif_reach_before_dl", current_lang()), type = "warning")
          return()
        }
        sf::st_write(sf::st_transform(r$edges, 4326), file, driver = "GeoJSON", delete_dsn = TRUE, quiet = TRUE)
      }
    )

    output$reach_stat_mean <- shiny::renderText({
      r <- reach_res()
      if (is.null(r)) return("--")
      val <- if (!is.null(r$summary$mean_km)) r$summary$mean_km else r$summary$mean_reach_km
      if (is.null(val) || is.na(val)) return("--")
      sprintf("%.2f km", val)
    })

    output$reach_stat_max <- shiny::renderText({
      r <- reach_res()
      if (is.null(r)) return("--")
      val <- if (!is.null(r$summary$max_km)) r$summary$max_km else r$summary$max_reach_km
      if (is.null(val) || is.na(val)) return("--")
      sprintf("%.2f km", val)
    })

    output$map_reach <- mapgl::renderMaplibre({
      edges_wgs <- net_edges_4326()
      shiny::req(edges_wgs)
      bb <- sf::st_bbox(edges_wgs)
      is_en <- current_lang() == "en"

      r <- reach_res()
      if (!is.null(r) && !is.null(r$edges$reachable_length_km)) {
        lens <- r$edges$reachable_length_km
        edges_wgs$reachable_length_km <- lens
        min_v <- stats::quantile(lens, 0.05, na.rm = TRUE)
        max_v <- stats::quantile(lens, 0.95, na.rm = TRUE)
        if (is.na(min_v) || is.na(max_v) || max_v <= min_v) max_v <- (min_v %||% 0) + 1
        norm_v <- pmin(pmax((lens - min_v) / (max_v - min_v), 0), 1)
        norm_v[is.na(norm_v)] <- 0
        pal <- scales::col_numeric("viridis", domain = c(0, 1))
        edges_wgs$color <- pal(norm_v)
        lens_clean <- ifelse(is.na(lens), 0, lens)
        edges_wgs$tooltip_text <- sprintf(
          .app_i18n("reach_tooltip_calc", current_lang()),
          lens_clean, seq_len(nrow(edges_wgs))
        )
      } else {
        edges_wgs$color <- "#546270"
        edges_wgs$tooltip_text <- sprintf(
          .app_i18n("reach_tooltip_base", current_lang()),
          seq_len(nrow(edges_wgs)), edges_wgs$length_m
        )
      }

      m <- mapgl::maplibre(
        style = mapgl::carto_style("positron"),
        bounds = bb
      ) |>
        mapgl::add_navigation_control() |>
        mapgl::add_scale_control() |>
        mapgl::add_line_layer(
          id = "reach_edges",
          source = edges_wgs,
          line_color = mapgl::get_column("color"),
          line_width = 3,
          line_opacity = 0.85,
          tooltip = "tooltip_text"
        )

      if (!is.null(r) && !is.null(r$edges$reachable_length_km)) {
        t_val <- as.numeric(input$reach_time_min %||% 10)
        min_km <- round(suppressWarnings(min(lens, na.rm = TRUE)), 2)
        max_km <- round(suppressWarnings(max(lens, na.rm = TRUE)), 2)
        if (is.infinite(min_km) || is.na(min_km)) min_km <- 0.0
        if (is.infinite(max_km) || is.na(max_km) || max_km <= min_km) max_km <- min_km + 1.0
        mid_km <- round((min_km + max_km) / 2, 2)

        m <- m |> mapgl::add_continuous_legend(
          legend_title = sprintf(.app_i18n("reach_legend_continuous", current_lang()), as.integer(t_val)),
          values = c(
            sprintf("%.1f km", min_km),
            sprintf("%.1f km", mid_km),
            sprintf("%.1f km", max_km)
          ),
          colors = c("#440154", "#3b528b", "#21908d", "#5dc863", "#fde725"),
          position = "bottom-right"
        )
      } else {
        m <- m |> mapgl::add_categorical_legend(
          legend_title = .app_i18n("reach_legend_title", current_lang()),
          values = c(.app_i18n("reach_legend_base", current_lang())),
          colors = c("#546270"),
          patch_shape = "line",
          position = "bottom-right"
        )
      }

      m
    })

    # -------------------------------------------------------------
    # 3. PESTANA: ISOCRONAS (ISOCHRONES)
    # -------------------------------------------------------------
    shiny::observeEvent(input$map_iso_click, {
      click <- input$map_iso_click
      if (!is.null(click$lng) && !is.null(click$lat)) {
        iso_origin_coords(c(click$lng, click$lat))
      }
    })

    output$iso_origin_label <- shiny::renderText({
      coords <- iso_origin_coords()
      if (is.null(coords)) {
        .app_i18n("iso_origin_default", current_lang())
      } else {
        sprintf(.app_i18n("iso_origin_fixed", current_lang()), coords[1], coords[2])
      }
    })

    # Helper reactive to extract cutoffs from either custom text or selectize
    active_iso_cutoffs <- shiny::reactive({
      custom_txt <- trimws(input$iso_custom_times_text %||% "")
      if (nzchar(custom_txt)) {
        matches <- regmatches(custom_txt, gregexpr("[0-9]+(?:\\.[0-9]+)?", custom_txt))[[1]]
        nums <- as.numeric(matches)
        valid_nums <- sort(unique(nums[!is.na(nums) & nums > 0]))
        if (length(valid_nums) > 0) return(valid_nums)
      }
      sel <- sort(unique(as.numeric(input$iso_cutoffs)))
      if (length(sel) == 0) c(5, 10, 15) else sel
    })

    # Real-time preview badge of the active cutoffs to be computed
    output$iso_times_preview <- shiny::renderUI({
      cuts <- active_iso_cutoffs()
      is_custom <- nzchar(trimws(input$iso_custom_times_text %||% ""))
      is_en <- current_lang() == "en"
      src_label <- if (is_en) {
        if (is_custom) "Detected cutoffs:" else "Selected cutoffs:"
      } else {
        if (is_custom) "Tiempos detectados:" else "Tiempos seleccionados:"
      }

      shiny::tags$div(
        style = "font-size: 0.8rem; background: #FFFFFF; border: 1px solid #E2DFD7; border-radius: 4px; padding: 6px 10px; margin: 8px 0;",
        shiny::tags$strong(style = "color: #546270;", src_label), " ",
        shiny::tags$span(style = "font-weight: 700; font-family: 'JetBrains Mono', monospace; color: #E27D18;", paste0(cuts, " min", collapse = ", "))
      )
    })

    shiny::observe({
      net <- current_net()
      shiny::req(net)
      coords <- iso_origin_coords()
      cutoffs <- active_iso_cutoffs()

      if (is.null(coords)) {
        giant_nodes <- net$nodes[net$nodes$is_giant, ]
        if (nrow(giant_nodes) == 0) giant_nodes <- net$nodes
        if (nrow(giant_nodes) == 0) return()
        pt_origin <- sf::st_coordinates(giant_nodes)[1, 1:2]
      } else {
        pt_wgs <- sf::st_sfc(sf::st_point(coords), crs = 4326)
        pt_proj <- sf::st_transform(pt_wgs, sf::st_crs(net$nodes))
        pt_origin <- sf::st_coordinates(pt_proj)[1, 1:2]
      }

      meth <- input$iso_method %||% "concave"
      do_rings <- isTRUE(input$iso_rings)

      tryCatch({
        iso <- walk_isochrone(
          network = net,
          origin = pt_origin,
          time_min = cutoffs,
          method = meth,
          rings = do_rings
        )
        iso_res(iso)
      }, error = function(e) {
        iso_res(NULL)
      })
    }) |> shiny::bindEvent(input$btn_calc_iso, current_net(), ignoreInit = FALSE)

    output$dl_iso_sf <- shiny::downloadHandler(
      filename = function() {
        paste0("isocronas_walkability_", format(Sys.time(), "%Y%m%d_%H%M%S"), ".geojson")
      },
      content = function(file) {
        iso <- iso_res()
        if (is.null(iso)) {
          shiny::showNotification(.app_i18n("notif_iso_before_dl", current_lang()), type = "warning")
          return()
        }
        sf::st_write(sf::st_transform(iso$polygons, 4326), file, driver = "GeoJSON", delete_dsn = TRUE, quiet = TRUE)
      }
    )

    output$table_iso_bands <- shiny::renderTable({
      iso <- iso_res()
      if (is.null(iso)) return(data.frame())
      p <- sf::st_drop_geometry(iso$polygons)
      cols <- c("interval", "time_min", "area_km2", "network_length_km", "n_edges")
      cols <- intersect(cols, names(p))
      res_tab <- p[, cols]
      if (current_lang() == "en") {
        names(res_tab) <- c("Time Band", "Cutoff (min)", "Area (km\u00b2)", "Accessible Network (km)", "Edges")[seq_along(cols)]
      } else {
        names(res_tab) <- c("Banda Temporal", "L\u00edmite (min)", "\u00c1rea (km\u00b2)", "Red Alcanzable (km)", "Tramos")[seq_along(cols)]
      }
      res_tab
    })

    output$map_iso <- mapgl::renderMaplibre({
      edges_wgs <- net_edges_4326()
      shiny::req(edges_wgs)
      bb <- sf::st_bbox(edges_wgs)
      is_en <- current_lang() == "en"

      m <- mapgl::maplibre(
        style = mapgl::carto_style("positron"),
        bounds = bb
      ) |>
        mapgl::add_navigation_control() |>
        mapgl::add_scale_control() |>
        mapgl::add_line_layer(
          id = "bg_streets",
          source = edges_wgs,
          line_color = "#546270",
          line_width = 1.2,
          line_opacity = 0.35
        )

      iso <- iso_res()
      if (!is.null(iso)) {
        polys_wgs <- sf::st_transform(iso$polygons, 4326)
        band_colors <- c("#1E6B52", "#2B6CB0", "#E27D18", "#C93B2B", "#6B46C1")
        polys_wgs$color <- band_colors[(seq_len(nrow(polys_wgs)) - 1) %% length(band_colors) + 1]

        if (is_en) {
          polys_wgs$popup_text <- sprintf("<strong>Band: %s</strong><br>Area: %.2f km\u00b2<br>Network: %.2f km",
            polys_wgs$interval %||% paste(polys_wgs$time_min, "min"),
            polys_wgs$area_km2,
            polys_wgs$network_length_km)
        } else {
          polys_wgs$popup_text <- sprintf("<strong>Banda: %s</strong><br>\u00c1rea: %.2f km\u00b2<br>Red: %.2f km",
            polys_wgs$interval %||% paste(polys_wgs$time_min, "min"),
            polys_wgs$area_km2,
            polys_wgs$network_length_km)
        }

        m <- m |>
          mapgl::add_fill_layer(
            id = "iso_polys",
            source = polys_wgs,
            fill_color = mapgl::get_column("color"),
            fill_opacity = 0.45,
            popup = "popup_text"
          ) |>
          mapgl::add_line_layer(
            id = "iso_borders",
            source = polys_wgs,
            line_color = mapgl::get_column("color"),
            line_width = 2
          )

        # Plot origin marker with wayfinding amber styling
        orig_wgs <- sf::st_transform(iso$origin, 4326)
        m <- m |>
          mapgl::add_circle_layer(
            id = "iso_center",
            source = orig_wgs,
            circle_color = "#E27D18",
            circle_radius = 6,
            circle_stroke_width = 2,
            circle_stroke_color = "#FFFFFF"
          )
      }
      m
    })

    # -------------------------------------------------------------
    # 4. PESTANA: RUTEO & CIRCUIDAD (ROUTING)
    # -------------------------------------------------------------
    shiny::observeEvent(input$map_route_click, {
      click <- input$map_route_click
      if (!is.null(click$lng) && !is.null(click$lat)) {
        if (input$route_mode == "origin") {
          route_pt_a(c(click$lng, click$lat))
        } else {
          route_pt_b(c(click$lng, click$lat))
        }
      }
    })

    shiny::observeEvent(input$btn_random_route, {
      net <- current_net()
      shiny::req(net)
      nodes_proj <- net$nodes[net$nodes$is_giant, ]
      if (nrow(nodes_proj) < 20) nodes_proj <- net$nodes
      n_cand <- nrow(nodes_proj)
      if (n_cand >= 2) {
        idx_a <- sample(seq_len(n_cand), 1)
        idx_b <- sample(seq_len(n_cand), 1)
        c_a <- sf::st_coordinates(sf::st_transform(nodes_proj[idx_a, ], 4326))[1, 1:2]
        c_b <- sf::st_coordinates(sf::st_transform(nodes_proj[idx_b, ], 4326))[1, 1:2]
        route_pt_a(c_a)
        route_pt_b(c_b)
      }
    })

    shiny::observe({
      net <- current_net()
      shiny::req(net)
      pa <- route_pt_a()
      pb <- route_pt_b()
      shiny::req(pa, pb)

      # Project points to network CRS
      sfc_a <- sf::st_transform(sf::st_sfc(sf::st_point(pa), crs = 4326), sf::st_crs(net$nodes))
      sfc_b <- sf::st_transform(sf::st_sfc(sf::st_point(pb), crs = 4326), sf::st_crs(net$nodes))

      tryCatch({
        r <- walk_shortest_path(net, from = sf::st_coordinates(sfc_a)[1, 1:2], to = sf::st_coordinates(sfc_b)[1, 1:2])
        route_res(r)
      }, error = function(e) {
        route_res(NULL)
      })
    }) |> shiny::bindEvent(input$btn_calc_route, input$btn_random_route)

    output$dl_route_sf <- shiny::downloadHandler(
      filename = function() {
        paste0("ruta_optima_caminata_", format(Sys.time(), "%Y%m%d_%H%M%S"), ".geojson")
      },
      content = function(file) {
        r <- route_res()
        if (is.null(r) || is.null(r$path_sf)) {
          shiny::showNotification(.app_i18n("notif_route_before_dl", current_lang()), type = "warning")
          return()
        }
        sf::st_write(sf::st_transform(r$path_sf, 4326), file, driver = "GeoJSON", delete_dsn = TRUE, quiet = TRUE)
      }
    )

    output$route_dist <- shiny::renderText({
      r <- route_res()
      if (is.null(r)) return("--")
      sprintf("%.1f m (%.2f km)", r$distance_m, r$distance_m / 1000)
    })

    output$route_time <- shiny::renderText({
      r <- route_res()
      if (is.null(r)) return("--")
      sprintf("%.1f min", r$time_min)
    })

    output$route_circuity <- shiny::renderText({
      r <- route_res()
      if (is.null(r)) return("--")
      sprintf("%.3f", r$circuity)
    })

    output$map_route <- mapgl::renderMaplibre({
      edges_wgs <- net_edges_4326()
      shiny::req(edges_wgs)
      bb <- sf::st_bbox(edges_wgs)

      m <- mapgl::maplibre(
        style = mapgl::carto_style("positron"),
        bounds = bb
      ) |>
        mapgl::add_navigation_control() |>
        mapgl::add_scale_control() |>
        # Red vial original en el fondo con transparencia
        mapgl::add_line_layer(
          id = "route_bg_streets",
          source = edges_wgs,
          line_color = "#546270",
          line_width = 1.6,
          line_opacity = 0.35
        )

      # Usar isolate para no re-renderizar el mapa base ni resetear el zoom
      # al fijar puntos o calcular la ruta
      pa <- shiny::isolate(route_pt_a())
      pb <- shiny::isolate(route_pt_b())

      if (!is.null(pa)) {
        pt_a_sf <- sf::st_sf(label = "Origen (A)", geometry = sf::st_sfc(sf::st_point(pa), crs = 4326))
        m <- m |> mapgl::add_circle_layer(
          id = "marker_a",
          source = pt_a_sf,
          circle_color = "#1E6B52",
          circle_radius = 8,
          circle_stroke_width = 2.5,
          circle_stroke_color = "#FFFFFF"
        )
      }

      if (!is.null(pb)) {
        pt_b_sf <- sf::st_sf(label = "Destino (B)", geometry = sf::st_sfc(sf::st_point(pb), crs = 4326))
        m <- m |> mapgl::add_circle_layer(
          id = "marker_b",
          source = pt_b_sf,
          circle_color = "#E27D18",
          circle_radius = 8,
          circle_stroke_width = 2.5,
          circle_stroke_color = "#FFFFFF"
        )
      }

      r <- shiny::isolate(route_res())
      if (!is.null(r) && !is.null(r$path_sf)) {
        path_wgs <- sf::st_transform(r$path_sf, 4326)
        path_wgs$tooltip_text <- sprintf(
          .app_i18n("route_tooltip", current_lang()),
          r$distance_m, r$time_min, r$circuity
        )

        m <- m |>
          mapgl::add_line_layer(
            id = "route_path_casing",
            source = path_wgs,
            line_color = "#FFFFFF",
            line_width = 7.0,
            line_opacity = 0.95
          ) |>
          mapgl::add_line_layer(
            id = "route_path",
            source = path_wgs,
            line_color = "#E27D18",
            line_width = 4.5,
            line_opacity = 1.0,
            tooltip = "tooltip_text"
          )
      }

      # Leyenda cartografica de ruteo
      m |> mapgl::add_categorical_legend(
        legend_title = .app_i18n("route_legend_title", current_lang()),
        values = c(.app_i18n("route_legend_path", current_lang()), .app_i18n("route_legend_base", current_lang())),
        colors = c("#E27D18", "#546270"),
        position = "bottom-right"
      )
    })

    # Actualizaciones reactivas de marcadores y ruta via proxy
    shiny::observeEvent(route_pt_a(), {
      proxy <- mapgl::maplibre_proxy("map_route")
      tryCatch(mapgl::clear_layer(proxy, "marker_a"), error = function(e) NULL)
      pa <- route_pt_a()
      if (!is.null(pa)) {
        pt_a_sf <- sf::st_sf(label = "Origen (A)", geometry = sf::st_sfc(sf::st_point(pa), crs = 4326))
        proxy |> mapgl::add_circle_layer(
          id = "marker_a",
          source = pt_a_sf,
          circle_color = "#10B981",
          circle_radius = 9,
          circle_stroke_width = 2.5,
          circle_stroke_color = "#FFFFFF"
        )
      }
    }, ignoreNULL = FALSE, ignoreInit = TRUE)

    shiny::observeEvent(route_pt_b(), {
      proxy <- mapgl::maplibre_proxy("map_route")
      tryCatch(mapgl::clear_layer(proxy, "marker_b"), error = function(e) NULL)
      pb <- route_pt_b()
      if (!is.null(pb)) {
        pt_b_sf <- sf::st_sf(label = "Destino (B)", geometry = sf::st_sfc(sf::st_point(pb), crs = 4326))
        proxy |> mapgl::add_circle_layer(
          id = "marker_b",
          source = pt_b_sf,
          circle_color = "#F97316",
          circle_radius = 9,
          circle_stroke_width = 2.5,
          circle_stroke_color = "#FFFFFF"
        )
      }
    }, ignoreNULL = FALSE, ignoreInit = TRUE)

    shiny::observeEvent(route_res(), {
      proxy <- mapgl::maplibre_proxy("map_route")
      tryCatch({
        mapgl::clear_layer(proxy, "route_path_casing")
        mapgl::clear_layer(proxy, "route_path")
      }, error = function(e) NULL)

      r <- route_res()
      if (!is.null(r) && !is.null(r$path_sf)) {
        path_wgs <- sf::st_transform(r$path_sf, 4326)
        path_wgs$tooltip_text <- sprintf(
          .app_i18n("route_tooltip", current_lang()),
          r$distance_m, r$time_min, r$circuity
        )

        proxy |>
          mapgl::add_line_layer(
            id = "route_path_casing",
            source = path_wgs,
            line_color = "#FFFFFF",
            line_width = 7.5,
            line_opacity = 0.95
          ) |>
          mapgl::add_line_layer(
            id = "route_path",
            source = path_wgs,
            line_color = "#E63946",
            line_width = 5.0,
            line_opacity = 1.0,
            tooltip = "tooltip_text"
          )
      }
    }, ignoreNULL = FALSE, ignoreInit = TRUE)

    # -------------------------------------------------------------
    # 5. PESTANA: MORFOLOGIA URBANA (MORPHOLOGY)
    # -------------------------------------------------------------
    morph_res <- shiny::reactive({
      net <- current_net()
      shiny::req(net)
      walk_intersection_density(net)
    })

    output$morph_density <- shiny::renderText({
      m <- morph_res()
      if (is.null(m)) return("--")
      val <- if (!is.null(m$summary$intersection_density_km2)) m$summary$intersection_density_km2 else m$intersection_density_km2
      if (is.null(val) || is.na(val)) return("--")
      sprintf("%.1f / km\u00b2", val)
    })

    output$morph_culdesac <- shiny::renderText({
      m <- morph_res()
      if (is.null(m)) return("--")
      val <- if (!is.null(m$summary$cul_de_sac_ratio)) m$summary$cul_de_sac_ratio * 100 else m$cul_de_sac_ratio_pct
      if (is.null(val) || is.na(val)) return("--")
      sprintf("%.1f %%", val)
    })

    output$morph_ortho <- shiny::renderText({
      m <- morph_res()
      if (is.null(m)) return("--")
      val <- if (!is.null(m$summary$grid_4way_ratio)) m$summary$grid_4way_ratio * 100 else m$orthogonality_ratio_pct
      if (is.null(val) || is.na(val)) return("--")
      sprintf("%.1f %%", val)
    })

    # Download handler for Morphology nodes sf
    output$dl_morph_sf <- shiny::downloadHandler(
      filename = function() {
        paste0("morfologia_cruces_", format(Sys.time(), "%Y%m%d_%H%M%S"), ".geojson")
      },
      content = function(file) {
        m <- morph_res()
        if (is.null(m) || is.null(m$nodes)) {
          shiny::showNotification(.app_i18n("notif_morph_no_nodes", current_lang()), type = "warning")
          return()
        }
        sf::st_write(sf::st_transform(m$nodes, 4326), file, driver = "GeoJSON", delete_dsn = TRUE, quiet = TRUE)
      }
    )

    output$map_morph <- mapgl::renderMaplibre({
      edges_wgs <- net_edges_4326()
      shiny::req(edges_wgs)
      bb <- sf::st_bbox(edges_wgs)

      m_calc <- morph_res()
      shiny::req(m_calc)
      nodes_sf <- sf::st_transform(m_calc$nodes, 4326)

      # Filter selected classes
      selected_classes <- as.integer(input$morph_classes)
      if (length(selected_classes) == 0) {
        nodes_filtered <- nodes_sf[0, ]
      } else {
        nodes_filtered <- nodes_sf[nodes_sf$degree %in% selected_classes |
                                   (4 %in% selected_classes & nodes_sf$degree >= 4), ]
      }

      # Color classification
      pal_deg <- function(d) {
        ifelse(d == 1, "#C93B2B", ifelse(d == 3, "#546270", "#1E6B52"))
      }
      if (nrow(nodes_filtered) > 0) {
        nodes_filtered$color <- pal_deg(nodes_filtered$degree)
        nodes_filtered$type_label <- sprintf(.app_i18n("morph_tooltip", current_lang()), nodes_filtered$junction_type, nodes_filtered$degree)
      } else {
        nodes_filtered$color <- character(0)
        nodes_filtered$type_label <- character(0)
      }

      m <- mapgl::maplibre(
        style = mapgl::carto_style("positron"),
        bounds = bb
      ) |>
        mapgl::add_navigation_control() |>
        mapgl::add_scale_control() |>
        mapgl::add_line_layer(
          id = "morph_streets",
          source = edges_wgs,
          line_color = "#546270",
          line_width = 1.2,
          line_opacity = 0.35
        )

      if (nrow(nodes_filtered) > 0) {
        m <- m |>
          mapgl::add_circle_layer(
            id = "morph_nodes",
            source = nodes_filtered,
            circle_color = mapgl::get_column("color"),
            circle_radius = 5,
            circle_stroke_width = 1.5,
            circle_stroke_color = "#FFFFFF",
            tooltip = "type_label"
          )
      }

      # Interactive Categorical Legend for morphology classes
      m |> mapgl::add_categorical_legend(
        legend_title = .app_i18n("morph_legend_title", current_lang()),
        values = c(
          .app_i18n("morph_legend_v1", current_lang()),
          .app_i18n("morph_legend_v3", current_lang()),
          .app_i18n("morph_legend_v4", current_lang())
        ),
        colors = c("#C93B2B", "#546270", "#1E6B52"),
        patch_shape = "circle",
        position = "bottom-right"
      )
    })

    # -------------------------------------------------------------
    # 6. PESTANA: ESCENARIOS E INTERMEDIACION (SCENARIOS & BETWEENNESS)
    # -------------------------------------------------------------
    calc_base_betweenness <- function() {
      net <- current_net()
      shiny::req(net)
      is_en <- current_lang() == "en"
      snap_r <- as.numeric(input$scen_snap_radius %||% 0)
      cut_r <- as.numeric(input$scen_analysis_radius %||% 0)
      tryCatch({
        shiny::withProgress(message = if (is_en) "Computing baseline street betweenness..." else "Calculando intermediaci\u00f3n de red base...", value = 0.3, {
          b <- walk_betweenness(
            network = net,
            snap_tolerance_m = snap_r,
            radius_m = if (cut_r > 0) cut_r else NULL
          )
          shiny::incProgress(0.7, detail = if (is_en) "Complete" else "Finalizado")
          bw_base_res(b)
          bw_sim_res(NULL)
          scen_res(NULL)
        })
      }, error = function(e) {
        shiny::showNotification(paste(if (is_en) "Betweenness notice:" else "Aviso en intermediaci\u00f3n:", e$message), type = "warning")
        bw_base_res(NULL)
      })
    }

    # Automatically compute baseline betweenness on network load (native Rust Brandes)
    shiny::observe({
      net <- current_net()
      shiny::req(net)
      calc_base_betweenness()
    }) |> shiny::bindEvent(current_net(), ignoreInit = FALSE)

    # Recalculate baseline when user explicitly requests
    shiny::observeEvent(input$btn_recalc_bw_base, {
      calc_base_betweenness()
      shiny::showNotification(.app_i18n("notif_bw_recalc_ok", current_lang()), type = "message")
    })

    # Populate edge choices when network or betweenness updates
    shiny::observe({
      net <- current_net()
      shiny::req(net)
      edges <- net$edges
      n_edges <- nrow(edges)
      is_en <- current_lang() == "en"

      if (n_edges > 0) {
        b_base <- bw_base_res()
        choices_vec <- as.character(seq_len(n_edges))
        names(choices_vec) <- vapply(seq_len(n_edges), function(i) {
          nm <- if ("name" %in% names(edges) && !is.na(edges$name[i]) && nzchar(trimws(edges$name[i]))) {
            edges$name[i]
          } else {
            if (is_en) paste0("Segment #", i) else paste0("Tramo #", i)
          }
          hw <- if ("highway" %in% names(edges) && !is.na(edges$highway[i])) edges$highway[i] else "street"
          bw_str <- if (!is.null(b_base) && !is.null(b_base$edges$betweenness[i])) {
            sprintf(if (is_en) " | Betweenness: %.0f" else " | Intermed: %.0f", b_base$edges$betweenness[i])
          } else {
            ""
          }
          sprintf("%s [#%d | %.0fm | %s%s]", nm, i, edges$length_m[i], hw, bw_str)
        }, character(1))
        curr_selected <- shiny::isolate(input$scen_edge_select)
        shiny::updateSelectizeInput(
          session,
          "scen_edge_select",
          choices = choices_vec,
          selected = curr_selected,
          server = TRUE
        )
      }
    })

    # Map click: toggle street selection
    shiny::observeEvent(input$map_scenarios_click, {
      clk <- input$map_scenarios_click
      shiny::req(clk, clk$lng, clk$lat)
      edges_wgs <- net_edges_4326()
      shiny::req(edges_wgs)

      pt <- sf::st_sfc(sf::st_point(c(clk$lng, clk$lat)), crs = 4326)
      near_idx <- sf::st_nearest_feature(pt, edges_wgs)
      if (length(near_idx) == 1 && !is.na(near_idx)) {
        curr <- as.character(input$scen_edge_select %||% character(0))
        target_str <- as.character(near_idx)
        if (target_str %in% curr) {
          new_sel <- setdiff(curr, target_str)
        } else {
          new_sel <- c(curr, target_str)
        }
        shiny::updateSelectizeInput(session, "scen_edge_select", selected = new_sel)
      }
    })

    # Clear selection button
    shiny::observeEvent(input$btn_clear_scen, {
      shiny::updateSelectizeInput(session, "scen_edge_select", selected = character(0))
      bw_sim_res(NULL)
      scen_res(NULL)
      shiny::updateRadioButtons(session, "scen_view_mode", selected = "base_bw")
    })

    # Sample random edges button
    shiny::observeEvent(input$btn_sample_random, {
      net <- current_net()
      shiny::req(net)
      n_edges <- nrow(net$edges)
      n_pick <- min(as.integer(input$scen_random_n %||% 3), n_edges)
      if (n_pick > 0) {
        sampled <- as.character(sample(seq_len(n_edges), n_pick))
        shiny::updateSelectizeInput(session, "scen_edge_select", selected = sampled)
      }
    })

    # Pick top bottleneck button
    shiny::observeEvent(input$btn_pick_top_bottleneck, {
      b <- bw_base_res()
      shiny::req(b)
      is_en <- current_lang() == "en"
      if (nrow(b$top_bottlenecks) > 0) {
        top_id <- as.character(b$top_bottlenecks$`# ID`[1])
        curr <- as.character(input$scen_edge_select %||% character(0))
        new_sel <- unique(c(curr, top_id))
        shiny::updateSelectizeInput(session, "scen_edge_select", selected = new_sel)
        shiny::showNotification(
          if (is_en) sprintf("Selected top critical bottleneck #%s (%s)", top_id, b$top_bottlenecks$Name[1]) else sprintf("Se seleccion\u00f3 el cuello de botella cr\u00edtico #%s (%s)", top_id, b$top_bottlenecks$Name[1]),
          type = "message"
        )
      }
    })

    # Info summary of selected edges
    output$scen_selected_info <- shiny::renderUI({
      sel <- as.integer(input$scen_edge_select)
      sel <- sel[!is.na(sel)]
      net <- current_net()
      is_en <- current_lang() == "en"

      if (length(sel) == 0 || is.null(net)) {
        return(shiny::tags$p(
          style = "font-size: 0.8rem; color: #6c757d; font-style: italic; margin-top: 4px;",
          if (is_en) "No segments selected. Click on the map or search above." else "Ning\u00fan tramo seleccionado. Haz clic en el mapa o b\u00fascalo arriba."
        ))
      }
      valid_sel <- sel[sel >= 1 & sel <= nrow(net$edges)]
      total_m <- sum(net$edges$length_m[valid_sel], na.rm = TRUE)
      shiny::tags$div(
        class = "alert alert-info py-1 px-2 my-2",
        style = "font-size: 0.82rem;",
        shiny::tags$strong(if (is_en) sprintf("%d segment(s) marked", length(valid_sel)) else sprintf("%d tramo(s) marcado(s)", length(valid_sel))),
        shiny::tags$span(sprintf(" \u2014 %.1f m (%.2f km)", total_m, total_m / 1000))
      )
    })

    # Run simulation on user-selected segments
    shiny::observeEvent(input$btn_sim_scenario, {
      net <- current_net()
      shiny::req(net)
      is_en <- current_lang() == "en"

      sel <- as.integer(input$scen_edge_select)
      sel <- sel[!is.na(sel)]
      valid_edges <- sel[sel >= 1 & sel <= nrow(net$edges)]
      if (length(valid_edges) == 0) {
        shiny::showNotification(.app_i18n("notif_bw_select_edge", current_lang()), type = "warning")
        return()
      }
      snap_r <- as.numeric(input$scen_snap_radius %||% 0)
      cut_r <- as.numeric(input$scen_analysis_radius %||% 0)
      tryCatch({
        shiny::withProgress(message = if (is_en) "Simulating street closures..." else "Simulando cierres viales...", value = 0.2, {
          shiny::incProgress(0.3, detail = if (is_en) "Recalculating shortest paths and betweenness shift..." else "Recalculando rutas y redistribuci\u00f3n de intermediaci\u00f3n...")
          sim <- walk_scenario_betweenness(
            network = net,
            closed_edges = valid_edges,
            snap_tolerance_m = snap_r,
            radius_m = if (cut_r > 0) cut_r else NULL,
            verbose = FALSE
          )
          bw_sim_res(sim)
          shiny::incProgress(0.3, detail = if (is_en) "Evaluating pedestrian accessibility shift..." else "Evaluando variaci\u00f3n de accesibilidad peatonal...")
          mod_net <- sim$mod_network
          comp <- walk_compare_scenarios(base = net, scenario = mod_net, time_min = 5.0, verbose = FALSE)
          scen_res(list(comp = comp, closed_edges = valid_edges, mod_net = mod_net))
          shiny::updateRadioButtons(session, "scen_view_mode", selected = "sim_bw")
          shiny::incProgress(0.2, detail = if (is_en) "Done" else "Listo")
        })
      }, error = function(e) {
        shiny::showNotification(sprintf(.app_i18n("notif_bw_error", current_lang()), e$message), type = "error")
      })
    })

    # Download handler for Baseline Betweenness GeoJSON
    output$dl_betweenness_base_sf <- shiny::downloadHandler(
      filename = function() {
        paste0("intermediacion_base_", format(Sys.time(), "%Y%m%d_%H%M%S"), ".geojson")
      },
      content = function(file) {
        b <- bw_base_res()
        if (is.null(b) || is.null(b$edges)) {
          shiny::showNotification(.app_i18n("notif_bw_no_base", current_lang()), type = "warning")
          return()
        }
        sf::st_write(sf::st_transform(b$edges, 4326), file, driver = "GeoJSON", delete_dsn = TRUE, quiet = TRUE)
      }
    )

    # Download handler for Simulation Closures GeoJSON
    output$dl_betweenness_sim_sf <- shiny::downloadHandler(
      filename = function() {
        paste0("simulacion_intermediacion_cierres_", format(Sys.time(), "%Y%m%d_%H%M%S"), ".geojson")
      },
      content = function(file) {
        s <- bw_sim_res()
        if (is.null(s) || is.null(s$edges)) {
          shiny::showNotification(.app_i18n("notif_bw_sim_before_dl", current_lang()), type = "warning")
          return()
        }
        sf::st_write(sf::st_transform(s$edges, 4326), file, driver = "GeoJSON", delete_dsn = TRUE, quiet = TRUE)
      }
    )

    # Download handler for Resulting Modified Network GeoJSON
    output$dl_scen_sf <- shiny::downloadHandler(
      filename = function() {
        paste0("red_modificada_post_cierre_", format(Sys.time(), "%Y%m%d_%H%M%S"), ".geojson")
      },
      content = function(file) {
        s <- scen_res()
        if (is.null(s) || is.null(s$mod_net)) {
          shiny::showNotification(.app_i18n("notif_bw_net_before_dl", current_lang()), type = "warning")
          return()
        }
        sf::st_write(sf::st_transform(s$mod_net$edges, 4326), file, driver = "GeoJSON", delete_dsn = TRUE, quiet = TRUE)
      }
    )

    # Value boxes
    output$scen_top_base_stat <- shiny::renderText({
      b <- bw_base_res()
      if (is.null(b) || nrow(b$top_bottlenecks) == 0) return("--")
      top_row <- b$top_bottlenecks[1, ]
      sprintf("%s [#%s | %.0f]", top_row$Name, top_row$`# ID`, top_row$Betweenness)
    })

    output$scen_top_sim_stat <- shiny::renderText({
      s <- bw_sim_res()
      if (is.null(s) || nrow(s$top_diverted) == 0) return("--")
      top_row <- s$top_diverted[1, ]
      sprintf("%s [#%s | \u0394 %+.0f]", top_row$Name, top_row$`# ID`, top_row$`Increase (Delta)`)
    })

    output$scen_closed_len <- shiny::renderText({
      sel <- as.integer(input$scen_edge_select)
      sel <- sel[!is.na(sel)]
      net <- current_net()
      if (length(sel) == 0 || is.null(net)) return("0.0 m")
      valid_sel <- sel[sel >= 1 & sel <= nrow(net$edges)]
      tot_m <- sum(net$edges$length_m[valid_sel], na.rm = TRUE)
      if (tot_m >= 1000) sprintf("%.2f km", tot_m / 1000) else sprintf("%.1f m", tot_m)
    })

    output$scen_delta_bw_stat <- shiny::renderText({
      s <- bw_sim_res()
      is_en <- current_lang() == "en"
      if (is.null(s)) {
        b <- bw_base_res()
        if (is.null(b)) return("--")
        sprintf(if (is_en) "%.0f (baseline mean)" else "%.0f (media base)", b$summary$mean_betweenness)
      } else {
        sprintf("%.0f \u2192 %.0f", s$summary$base_mean, s$summary$sim_mean)
      }
    })

    # Tables
    output$table_top_diverted <- shiny::renderTable({
      s <- bw_sim_res()
      is_en <- current_lang() == "en"
      if (is.null(s) || nrow(s$top_diverted) == 0) {
        msg <- if (is_en) "Run a simulation to identify which streets assume the highest betweenness due to closures." else "Ejecuta una simulaci\u00f3n para identificar qu\u00e9 v\u00edas asumen mayor intermediaci\u00f3n producto del cierre."
        status_col <- if (is_en) "Status" else "Estado"
        df <- data.frame(val = msg, stringsAsFactors = FALSE)
        names(df) <- status_col
        return(df)
      }
      tab <- s$top_diverted
      if (!is_en && ncol(tab) == 8L) {
        names(tab) <- c("# ID", "Nombre", "Tipo", "Longitud (m)", "Intermed. Base", "Intermed. Post-Cierre", "Incremento (Delta)", "Norm Post-Cierre")
      }
      tab
    }, striped = TRUE, hover = TRUE, bordered = TRUE)

    output$table_closed_edges <- shiny::renderTable({
      net <- current_net()
      sel <- as.integer(input$scen_edge_select)
      sel <- sel[!is.na(sel)]
      is_en <- current_lang() == "en"
      status_col <- if (is_en) "Status" else "Estado"

      if (length(sel) == 0 || is.null(net)) {
        msg <- if (is_en) "No segments selected. Click on the map or search above." else "No hay tramos seleccionados. Haz clic en el mapa o b\u00fascalos en el buscador superior."
        df <- data.frame(val = msg, stringsAsFactors = FALSE)
        names(df) <- status_col
        return(df)
      }
      valid_sel <- sel[sel >= 1 & sel <= nrow(net$edges)]
      if (length(valid_sel) == 0) {
        df <- data.frame(val = if (is_en) "Invalid segments." else "Tramos inv\u00e1lidos.", stringsAsFactors = FALSE)
        names(df) <- status_col
        return(df)
      }
      sub_edges <- net$edges[valid_sel, , drop = FALSE]
      b_base <- bw_base_res()
      names_col <- if ("name" %in% names(sub_edges)) {
        v <- sub_edges$name
        ifelse(is.na(v) | v == "", if (is_en) "(Unnamed)" else "(Sin nombre)", v)
      } else {
        if (is_en) paste0("Segment #", valid_sel) else paste0("Tramo #", valid_sel)
      }
      type_col <- if ("highway" %in% names(sub_edges)) {
        v <- sub_edges$highway
        ifelse(is.na(v), if (is_en) "street" else "v\u00eda", v)
      } else {
        if (is_en) "street" else "v\u00eda"
      }
      bw_col <- if (!is.null(b_base) && !is.null(b_base$edges$betweenness)) {
        round(b_base$edges$betweenness[valid_sel], 1)
      } else {
        rep(NA_real_, length(valid_sel))
      }

      if (is_en) {
        data.frame(
          `# ID` = valid_sel,
          Name = names_col,
          Type = type_col,
          `Length (m)` = round(sub_edges$length_m, 1),
          `Base Betweenness` = bw_col,
          check.names = FALSE
        )
      } else {
        data.frame(
          `# ID` = valid_sel,
          Nombre = names_col,
          Tipo = type_col,
          `Longitud (m)` = round(sub_edges$length_m, 1),
          `Intermed. Base` = bw_col,
          check.names = FALSE
        )
      }
    }, striped = TRUE, hover = TRUE, bordered = TRUE)

    # Render MapLibre map for Scenarios
    output$map_scenarios <- mapgl::renderMaplibre({
      edges_wgs <- net_edges_4326()
      shiny::req(edges_wgs)
      bb <- sf::st_bbox(edges_wgs)
      is_en <- current_lang() == "en"

      mode <- input$scen_view_mode %||% "base_bw"
      b_base <- bw_base_res()
      b_sim <- bw_sim_res()

      m <- mapgl::maplibre(
        style = mapgl::carto_style("positron"),
        bounds = bb
      ) |>
        mapgl::add_navigation_control() |>
        mapgl::add_scale_control()

      sel <- as.integer(input$scen_edge_select)
      sel <- sel[!is.na(sel) & sel >= 1 & sel <= nrow(edges_wgs)]

      if (mode == "base_bw" || is.null(b_sim)) {
        # Visualizing baseline betweenness
        if (!is.null(b_base)) {
          b_edges_wgs <- sf::st_transform(b_base$edges, 4326)
          if (is_en) {
            b_edges_wgs$tooltip_text <- sprintf(
              "<strong>%s</strong> [#%s]<br>Type: %s | Length: %.1fm<br>Betweenness: %.0f (Norm: %.1f)<br>Percentile: %.1f%% (%s)<br><em>Click to select/unselect for closure</em>",
              if ("name" %in% names(b_edges_wgs)) ifelse(is.na(b_edges_wgs$name) | b_edges_wgs$name == "", "(Unnamed)", b_edges_wgs$name) else paste0("Segment #", b_edges_wgs$edge_id),
              b_edges_wgs$edge_id,
              if ("highway" %in% names(b_edges_wgs)) ifelse(is.na(b_edges_wgs$highway), "street", b_edges_wgs$highway) else "street",
              b_edges_wgs$length_m,
              b_edges_wgs$betweenness,
              b_edges_wgs$betweenness_norm,
              b_edges_wgs$betweenness_pctl,
              b_edges_wgs$bottleneck_class
            )
          } else {
            b_edges_wgs$tooltip_text <- sprintf(
              "<strong>%s</strong> [#%s]<br>Tipo: %s | Longitud: %.1fm<br>Intermediaci\u00f3n: %.0f (Norm: %.1f)<br>Percentil: %.1f%% (%s)<br><em>Haz clic para marcar o desmarcar para cierre</em>",
              if ("name" %in% names(b_edges_wgs)) ifelse(is.na(b_edges_wgs$name) | b_edges_wgs$name == "", "(Sin nombre)", b_edges_wgs$name) else paste0("Tramo #", b_edges_wgs$edge_id),
              b_edges_wgs$edge_id,
              if ("highway" %in% names(b_edges_wgs)) ifelse(is.na(b_edges_wgs$highway), "calle", b_edges_wgs$highway) else "calle",
              b_edges_wgs$length_m,
              b_edges_wgs$betweenness,
              b_edges_wgs$betweenness_norm,
              b_edges_wgs$betweenness_pctl,
              b_edges_wgs$bottleneck_class
            )
          }

          m <- m |>
            mapgl::add_line_layer(
              id = "scen_base_bw_streets",
              source = b_edges_wgs,
              line_color = mapgl::get_column("color"),
              line_width = 3.0,
              line_opacity = 0.85,
              tooltip = "tooltip_text"
            )
        } else {
          m <- m |>
            mapgl::add_line_layer(
              id = "scen_default_streets",
              source = edges_wgs,
              line_color = "#546270",
              line_width = 1.8,
              line_opacity = 0.5
            )
        }

        # Highlight marked edges for closure
        if (length(sel) > 0) {
          marked_wgs <- edges_wgs[sel, ]
          marked_wgs$tooltip_text <- if (is_en) paste0("Segment #", sel, " [Marked for closure]") else paste0("Tramo #", sel, " [Marcado para clausura]")
          m <- m |>
            mapgl::add_line_layer(
              id = "scen_marked_streets",
              source = marked_wgs,
              line_color = "#111827",
              line_width = 5.0,
              line_dasharray = c(2, 2),
              tooltip = "tooltip_text"
            )
        }

        m <- m |> mapgl::add_categorical_legend(
          legend_title = if (is_en) "Baseline Betweenness (Bottlenecks)" else "Intermediaci\u00f3n Base (Cuellos de Botella)",
          values = if (is_en) {
            c("Critical (Top 10% - Bottleneck)", "High (Top 25% - Main Connector)", "Medium (Secondary Connector)", "Low (Local / Capillary Flow)", "Marked for Closure")
          } else {
            c("Cr\u00edtico (Top 10% - Cuello de Botella)", "Alto (Top 25% - Conector Principal)", "Medio (Conector Secundario)", "Bajo (Tr\u00e1fico Local / Capilar)", "Marcado para Clausura")
          },
          colors = c("#D90429", "#F77F00", "#FCBF49", "#457B9D", "#111827"),
          circular_patches = FALSE,
          position = "bottom-right"
        )

      } else if (mode == "sim_bw") {
        # Visualizing simulation post-closure betweenness
        sim_edges_wgs <- sf::st_transform(b_sim$edges, 4326)
        open_wgs <- sim_edges_wgs[!sim_edges_wgs$is_closed, ]
        closed_wgs <- sim_edges_wgs[sim_edges_wgs$is_closed, ]

        if (is_en) {
          open_wgs$tooltip_text <- sprintf(
            "<strong>%s</strong> [#%s]<br>Type: %s | Length: %.1fm<br>Post-Closure Betweenness: %.0f (Norm: %.1f)<br>Baseline: %.0f (\u0394: %+.0f)<br>Status: %s",
            if ("name" %in% names(open_wgs)) ifelse(is.na(open_wgs$name) | open_wgs$name == "", "(Unnamed)", open_wgs$name) else paste0("Segment #", open_wgs$edge_id),
            open_wgs$edge_id,
            if ("highway" %in% names(open_wgs)) ifelse(is.na(open_wgs$highway), "street", open_wgs$highway) else "street",
            open_wgs$length_m,
            open_wgs$betweenness_sim,
            open_wgs$betweenness_sim_norm,
            open_wgs$betweenness_base,
            open_wgs$delta_betweenness,
            open_wgs$status
          )
        } else {
          open_wgs$tooltip_text <- sprintf(
            "<strong>%s</strong> [#%s]<br>Tipo: %s | Longitud: %.1fm<br>Intermediaci\u00f3n Post-Cierre: %.0f (Norm: %.1f)<br>Base: %.0f (\u0394: %+.0f)<br>Estado: %s",
            if ("name" %in% names(open_wgs)) ifelse(is.na(open_wgs$name) | open_wgs$name == "", "(Sin nombre)", open_wgs$name) else paste0("Tramo #", open_wgs$edge_id),
            open_wgs$edge_id,
            if ("highway" %in% names(open_wgs)) ifelse(is.na(open_wgs$highway), "calle", open_wgs$highway) else "calle",
            open_wgs$length_m,
            open_wgs$betweenness_sim,
            open_wgs$betweenness_sim_norm,
            open_wgs$betweenness_base,
            open_wgs$delta_betweenness,
            open_wgs$status
          )
        }

        m <- m |>
          mapgl::add_line_layer(
            id = "scen_sim_open_streets",
            source = open_wgs,
            line_color = mapgl::get_column("color_sim"),
            line_width = 3.2,
            line_opacity = 0.9,
            tooltip = "tooltip_text"
          )

        if (nrow(closed_wgs) > 0) {
          closed_wgs$tooltip_text <- if (is_en) paste0("Segment #", closed_wgs$edge_id, " [Closed / Pedestrianized]") else paste0("Tramo #", closed_wgs$edge_id, " [Clausurado / Peatonalizado]")
          m <- m |>
            mapgl::add_line_layer(
              id = "scen_sim_closed_streets",
              source = closed_wgs,
              line_color = "#111827",
              line_width = 4.5,
              line_dasharray = c(2, 2),
              tooltip = "tooltip_text"
            )
        }

        m <- m |> mapgl::add_categorical_legend(
          legend_title = if (is_en) "Post-Closure Betweenness" else "Intermediaci\u00f3n Post-Cierre",
          values = if (is_en) {
            c("Critical Post-Closure (Top 10%)", "High Post-Closure (Top 25%)", "Medium Post-Closure", "Low Post-Closure", "Closed / Pedestrianized")
          } else {
            c("Cr\u00edtico Post-Cierre (Top 10%)", "Alto Post-Cierre (Top 25%)", "Medio Post-Cierre", "Bajo Post-Cierre", "Clausurado / Peatonalizado")
          },
          colors = c("#D90429", "#F77F00", "#FCBF49", "#457B9D", "#111827"),
          patch_shape = "square",
          position = "bottom-right"
        )

      } else {
        # Visualizing delta betweenness (diversions and stress shifts)
        sim_edges_wgs <- sf::st_transform(b_sim$edges, 4326)
        open_wgs <- sim_edges_wgs[!sim_edges_wgs$is_closed, ]
        closed_wgs <- sim_edges_wgs[sim_edges_wgs$is_closed, ]

        if (is_en) {
          open_wgs$tooltip_text <- sprintf(
            "<strong>%s</strong> [#%s]<br>Flow Shift (\u0394): %+.0f<br>Base: %.0f \u2192 Post-Closure: %.0f<br>Status: %s",
            if ("name" %in% names(open_wgs)) ifelse(is.na(open_wgs$name) | open_wgs$name == "", "(Unnamed)", open_wgs$name) else paste0("Segment #", open_wgs$edge_id),
            open_wgs$edge_id,
            open_wgs$delta_betweenness,
            open_wgs$betweenness_base,
            open_wgs$delta_betweenness + open_wgs$betweenness_base,
            open_wgs$status
          )
        } else {
          open_wgs$tooltip_text <- sprintf(
            "<strong>%s</strong> [#%s]<br>Variaci\u00f3n de Flujo (\u0394): %+.0f<br>Base: %.0f \u2192 Post-Cierre: %.0f<br>Estado: %s",
            if ("name" %in% names(open_wgs)) ifelse(is.na(open_wgs$name) | open_wgs$name == "", "(Sin nombre)", open_wgs$name) else paste0("Tramo #", open_wgs$edge_id),
            open_wgs$edge_id,
            open_wgs$delta_betweenness,
            open_wgs$betweenness_base,
            open_wgs$delta_betweenness + open_wgs$betweenness_base,
            open_wgs$status
          )
        }

        m <- m |>
          mapgl::add_line_layer(
            id = "scen_delta_open_streets",
            source = open_wgs,
            line_color = mapgl::get_column("color_delta"),
            line_width = 3.5,
            line_opacity = 0.9,
            tooltip = "tooltip_text"
          )

        if (nrow(closed_wgs) > 0) {
          closed_wgs$tooltip_text <- if (is_en) paste0("Segment #", closed_wgs$edge_id, " [Closed / Pedestrianized]") else paste0("Tramo #", closed_wgs$edge_id, " [Clausurado / Peatonalizado]")
          m <- m |>
            mapgl::add_line_layer(
              id = "scen_delta_closed_streets",
              source = closed_wgs,
              line_color = "#111827",
              line_width = 4.5,
              line_dasharray = c(2, 2),
              tooltip = "tooltip_text"
            )
        }

        m <- m |> mapgl::add_categorical_legend(
          legend_title = if (is_en) "Betweenness Shift (\u0394 Detours)" else "Variaci\u00f3n de Intermediaci\u00f3n (\u0394 Desv\u00edos)",
          values = if (is_en) {
            c("Major Increase (\u0394 Critical Detour)", "Moderate Increase", "Neutral / No Change", "Reduction (\u0394 Relieved)", "Closed")
          } else {
            c("Fuerte Aumento (\u0394 Desv\u00edo Cr\u00edtico)", "Aumento Moderado", "Neutro / Sin Cambio", "Reducci\u00f3n (\u0394 Aliviado)", "Clausurado")
          },
          colors = c("#D90429", "#F77F00", "#94A3B8", "#2A9D8F", "#111827"),
          patch_shape = "square",
          position = "bottom-right"
        )
      }

      m
    })

    # -------------------------------------------------------------
    # 7. GENERADOR DE CODIGO R REPRODUCIBLE (ESTILO ESQUISSE)
    # -------------------------------------------------------------
    shiny::observeEvent(input$code_copied_trigger, {
      shiny::showNotification(.app_i18n("notif_code_copied", current_lang()), type = "message", duration = 3)
    })

    generated_code_reactive <- shiny::reactive({
      city <- input$city_choice
      spd <- input$param_speed
      do_rep <- isTRUE(input$param_repair)
      rep <- if (do_rep) "TRUE" else "FALSE"
      plan <- if (do_rep && isTRUE(input$param_planarize %||% TRUE)) "TRUE" else "FALSE"
      snap_tol <- if (do_rep) as.numeric(input$param_snap_tol %||% 2.0) else 0.0
      filt <- input$code_module_filter
      is_en <- current_lang() == "en"

      header_txt <- if (is_en) {
        c(
          "# ====================================================================",
          "# Pedestrian Walkability Analysis with the {walkability} Package",
          "# Reproducible script generated automatically by the interactive app",
          paste0("# Generation timestamp: ", format(Sys.time(), "%Y-%m-%d %H:%M:%S")),
          "# ====================================================================",
          "",
          "library(walkability)",
          "library(sf)",
          ""
        )
      } else {
        c(
          "# ====================================================================",
          "# An\u00e1lisis de Transitabilidad Peatonal con el Paquete {walkability}",
          "# Script reproducible generado autom\u00e1ticamente por la aplicaci\u00f3n",
          paste0("# Fecha de generaci\u00f3n: ", format(Sys.time(), "%Y-%m-%d %H:%M:%S")),
          "# ====================================================================",
          "",
          "library(walkability)",
          "library(sf)",
          ""
        )
      }

      # 1. Red
      net_code <- if (is_en) {
        c("# --- 1. Street Network Construction & Topological Repair ---")
      } else {
        c("# --- 1. Construcci\u00f3n y Reparaci\u00f3n Topol\u00f3gica de la Red Vial ---")
      }

      if (city == "custom") {
        meta <- network_meta()
        fname <- if (!is.null(meta$target_file)) meta$target_file else "streets.gpkg"
        epsg_code <- if (!is.null(meta$epsg)) meta$epsg else 32719
        if (is_en) {
          net_code <- c(net_code,
            sprintf("# Dataset uploaded during session: %s (%s)", fname, meta$format %||% "spatial file"),
            sprintf("street_data <- sf::st_read('%s')", fname),
            "# Ensure 2D geometry and projected metric CRS (UTM):",
            "street_data <- sf::st_zm(street_data, drop = TRUE, what = 'ZM')",
            "if (sf::st_is_longlat(street_data)) {",
            sprintf("  street_data <- sf::st_transform(street_data, %d)", epsg_code),
            "}",
            sprintf("net <- walk_build_network(street_data, walk_speed_kmh = %.1f, repair = %s, planarize = %s, snap_tolerance_m = %.1f)", spd, rep, plan, snap_tol)
          )
        } else {
          net_code <- c(net_code,
            sprintf("# Archivo cargado en sesi\u00f3n: %s (%s)", fname, meta$format %||% "archivo espacial"),
            sprintf("datos_calles <- sf::st_read('%s')", fname),
            "# Asegurar geometr\u00eda 2D y proyecci\u00f3n m\u00e9trica (UTM):",
            "datos_calles <- sf::st_zm(datos_calles, drop = TRUE, what = 'ZM')",
            "if (sf::st_is_longlat(datos_calles)) {",
            sprintf("  datos_calles <- sf::st_transform(datos_calles, %d)", epsg_code),
            "}",
            sprintf("net <- walk_build_network(datos_calles, walk_speed_kmh = %.1f, repair = %s, planarize = %s, snap_tolerance_m = %.1f)", spd, rep, plan, snap_tol)
          )
        }
      } else {
        ds_name <- paste0("streets_", city)
        net_code <- c(net_code,
          sprintf("utils::data(%s, package = 'walkability')", ds_name),
          sprintf("net <- walk_build_network(%s, walk_speed_kmh = %.1f, repair = %s, planarize = %s, snap_tolerance_m = %.1f)", ds_name, spd, rep, plan, snap_tol)
        )
      }
      net_code <- c(net_code, "print(net)", "")

      # 2. Reach
      t_reach <- input$reach_time_min
      if (is.null(t_reach)) t_reach <- 10
      reach_code <- if (is_en) {
        c(
          "# --- 2. Pedestrian Reach (10-min Walk Reach / Multi-threaded Rust) ---",
          sprintf("reach <- walk_compute_reach(net, time_min = %.1f)", t_reach),
          "print(reach)",
          "plot(reach)",
          "# sf::st_write(reach$edges, 'pedestrian_reach.geojson', delete_dsn = TRUE)",
          ""
        )
      } else {
        c(
          "# --- 2. Alcance Peatonal (10-min Reach / Rust Multi-hilo) ---",
          sprintf("reach <- walk_compute_reach(net, time_min = %.1f)", t_reach),
          "print(reach)",
          "plot(reach)",
          "# sf::st_write(reach$edges, 'red_alcance_peatonal.geojson', delete_dsn = TRUE)",
          ""
        )
      }

      # 3. Isochrones
      iso_orig <- iso_origin_coords()
      cuts <- active_iso_cutoffs()
      cutoffs_str <- paste(cuts, collapse = ", ")
      method_str <- if (!is.null(input$iso_method)) input$iso_method else "concave"
      rings_str <- if (isTRUE(input$iso_rings)) "TRUE" else "FALSE"

      if (is.null(iso_orig)) {
        iso_orig_line <- if (is_en) {
          "origin_coord <- sf::st_coordinates(net$nodes[net$nodes$is_giant, ])[1, 1:2]"
        } else {
          "origen_coord <- sf::st_coordinates(net$nodes[net$nodes$is_giant, ])[1, 1:2]"
        }
      } else {
        iso_orig_line <- if (is_en) {
          sprintf("origin_coord <- c(%.6f, %.6f)  # Coordinate selected on map", iso_orig[1], iso_orig[2])
        } else {
          sprintf("origen_coord <- c(%.6f, %.6f)  # Coordenada fijada en mapa", iso_orig[1], iso_orig[2])
        }
      }

      iso_code <- if (is_en) {
        c(
          "# --- 3. Multi-cutoff Isochrones (Non-Overlapping Rings) ---",
          iso_orig_line,
          "origin_sf <- sf::st_sfc(sf::st_point(origin_coord), crs = 4326)",
          "origin_proj <- sf::st_transform(origin_sf, sf::st_crs(net$nodes))",
          sprintf("iso <- walk_isochrone(net, origin = sf::st_coordinates(origin_proj)[1, 1:2], time_min = c(%s), method = '%s', rings = %s)",
                  cutoffs_str, method_str, rings_str),
          "print(iso)",
          "plot(iso)",
          "# sf::st_write(iso$polygons, 'multi_isochrones.geojson', delete_dsn = TRUE)",
          ""
        )
      } else {
        c(
          "# --- 3. Is\u00f3cronas Multitemporales (Anillos No Superpuestos) ---",
          iso_orig_line,
          "origen_sf <- sf::st_sfc(sf::st_point(origen_coord), crs = 4326)",
          "origen_proj <- sf::st_transform(origen_sf, sf::st_crs(net$nodes))",
          sprintf("iso <- walk_isochrone(net, origin = sf::st_coordinates(origen_proj)[1, 1:2], time_min = c(%s), method = '%s', rings = %s)",
                  cutoffs_str, method_str, rings_str),
          "print(iso)",
          "plot(iso)",
          "# sf::st_write(iso$polygons, 'isocronas_multitemporales.geojson', delete_dsn = TRUE)",
          ""
        )
      }

      # 4. Route
      pa <- route_pt_a()
      pb <- route_pt_b()
      if (is.null(pa) || is.null(pb)) {
        route_setup <- if (is_en) {
          c(
            "coords_giant <- sf::st_coordinates(sf::st_transform(net$nodes[net$nodes$is_giant, ], 4326))",
            "point_a <- coords_giant[1, 1:2]",
            "point_b <- coords_giant[min(50, nrow(coords_giant)), 1:2]"
          )
        } else {
          c(
            "coords_giant <- sf::st_coordinates(sf::st_transform(net$nodes[net$nodes$is_giant, ], 4326))",
            "punto_a <- coords_giant[1, 1:2]",
            "punto_b <- coords_giant[min(50, nrow(coords_giant)), 1:2]"
          )
        }
      } else {
        route_setup <- if (is_en) {
          c(
            sprintf("point_a <- c(%.6f, %.6f)  # Origin", pa[1], pa[2]),
            sprintf("point_b <- c(%.6f, %.6f)  # Destination", pb[1], pb[2])
          )
        } else {
          c(
            sprintf("punto_a <- c(%.6f, %.6f)  # Origen", pa[1], pa[2]),
            sprintf("punto_b <- c(%.6f, %.6f)  # Destino", pb[1], pb[2])
          )
        }
      }

      route_code <- if (is_en) {
        c(
          "# --- 4. Point-to-Point Routing & Circuity Ratio (Dijkstra Min-Heap) ---",
          route_setup,
          "pt_a_proj <- sf::st_transform(sf::st_sfc(sf::st_point(point_a), crs = 4326), sf::st_crs(net$nodes))",
          "pt_b_proj <- sf::st_transform(sf::st_sfc(sf::st_point(point_b), crs = 4326), sf::st_crs(net$nodes))",
          "route <- walk_shortest_path(net, from = sf::st_coordinates(pt_a_proj)[1, 1:2], to = sf::st_coordinates(pt_b_proj)[1, 1:2])",
          "print(route)",
          "plot(route, network = net)",
          "# sf::st_write(route$path_sf, 'optimal_path.geojson', delete_dsn = TRUE)",
          ""
        )
      } else {
        c(
          "# --- 4. Ruteo Punto a Punto y Ratio de Circuidad (Dijkstra Min-Heap) ---",
          route_setup,
          "pt_a_proj <- sf::st_transform(sf::st_sfc(sf::st_point(punto_a), crs = 4326), sf::st_crs(net$nodes))",
          "pt_b_proj <- sf::st_transform(sf::st_sfc(sf::st_point(punto_b), crs = 4326), sf::st_crs(net$nodes))",
          "ruta <- walk_shortest_path(net, from = sf::st_coordinates(pt_a_proj)[1, 1:2], to = sf::st_coordinates(pt_b_proj)[1, 1:2])",
          "print(ruta)",
          "plot(ruta, network = net)",
          "# sf::st_write(ruta$path_sf, 'ruta_optima_caminata.geojson', delete_dsn = TRUE)",
          ""
        )
      }

      # 5. Morphology
      classes_vec <- paste(input$morph_classes, collapse = ", ")
      if (!nzchar(classes_vec)) classes_vec <- "1, 3, 4"
      morph_code <- if (is_en) {
        c(
          "# --- 5. Urban Morphology & Intersection Density (Node Valence) ---",
          "morph <- walk_intersection_density(net)",
          "print(morph)",
          "plot(morph)",
          sprintf("# Filter by selected degree classes (degrees %s):", classes_vec),
          sprintf("nodes_sel <- morph$nodes[morph$nodes$degree %%in%% c(%s), ]", classes_vec),
          "# sf::st_write(nodes_sel, 'morphology_nodes.geojson', delete_dsn = TRUE)",
          ""
        )
      } else {
        c(
          "# --- 5. Morfolog\u00eda Urbana y Densidad de Cruces (Topolog\u00eda de Nodos) ---",
          "morfologia <- walk_intersection_density(net)",
          "print(morfologia)",
          "plot(morfologia)",
          sprintf("# Filtrar por clases seleccionadas (grados %s):", classes_vec),
          sprintf("nodos_sel <- morfologia$nodes[morfologia$nodes$degree %%in%% c(%s), ]", classes_vec),
          "# sf::st_write(nodos_sel, 'nodos_morfologia_urbana.geojson', delete_dsn = TRUE)",
          ""
        )
      }

      # 6. Scenarios and Betweenness Centrality
      sel_edges <- as.integer(input$scen_edge_select)
      sel_edges <- sel_edges[!is.na(sel_edges)]
      if (length(sel_edges) == 0) {
        sel_edges_str <- "c(5, 10)"
      } else {
        sel_edges_str <- paste0("c(", paste(sel_edges, collapse = ", "), ")")
      }
      snap_val <- as.numeric(input$scen_snap_radius %||% 0)
      cut_val <- as.numeric(input$scen_analysis_radius %||% 0)
      cut_str <- if (cut_val > 0) paste0(", radius_m = ", cut_val) else ""

      scen_code <- if (is_en) {
        c(
          "# --- 6. Betweenness Centrality & Street Closure Simulation ---",
          sprintf("baseline_bw <- walk_betweenness(net, snap_tolerance_m = %s%s)", snap_val, cut_str),
          "print(baseline_bw)",
          "plot(baseline_bw)",
          "",
          "# Simulated street closure and resulting detour shift:",
          sprintf("closed_segments <- %s", sel_edges_str),
          sprintf("sim <- walk_scenario_betweenness(net, closed_edges = closed_segments, snap_tolerance_m = %s%s)", snap_val, cut_str),
          "print(sim)",
          "# Streets bearing the highest load increase due to closures:",
          "head(sim$top_diverted, 5)",
          "# sf::st_write(baseline_bw$edges, 'baseline_betweenness.geojson', delete_dsn = TRUE)",
          "# sf::st_write(sim$edges, 'simulated_betweenness.geojson', delete_dsn = TRUE)",
          ""
        )
      } else {
        c(
          "# --- 6. Centralidad de Intermediaci\u00f3n (Betweenness) y Simulaci\u00f3n de Cierres ---",
          sprintf("intermediacion_base <- walk_betweenness(net, snap_tolerance_m = %s%s)", snap_val, cut_str),
          "print(intermediacion_base)",
          "plot(intermediacion_base)",
          "",
          "# Simulaci\u00f3n de intervenci\u00f3n y desv\u00edos resultantes:",
          sprintf("tramos_clausura <- %s", sel_edges_str),
          sprintf("simulacion <- walk_scenario_betweenness(net, closed_edges = tramos_clausura, snap_tolerance_m = %s%s)", snap_val, cut_str),
          "print(simulacion)",
          "# V\u00edas que asumen mayor intermediaci\u00f3n producto del cierre:",
          "head(simulacion$top_diverted, 5)",
          "# sf::st_write(intermediacion_base$edges, 'intermediacion_base.geojson', delete_dsn = TRUE)",
          "# sf::st_write(simulacion$edges, 'simulacion_intermediacion_cierres.geojson', delete_dsn = TRUE)",
          ""
        )
      }

      content_map <- list(
        all = c(header_txt, net_code, reach_code, iso_code, route_code, morph_code, scen_code),
        network = c(header_txt, net_code),
        reach = c(header_txt, net_code, reach_code),
        iso = c(header_txt, net_code, iso_code),
        route = c(header_txt, net_code, route_code),
        morph = c(header_txt, net_code, morph_code),
        scen = c(header_txt, net_code, scen_code)
      )

      chosen_filter <- if (!is.null(filt)) filt else "all"
      res_lines <- content_map[[chosen_filter]]
      if (is.null(res_lines)) res_lines <- content_map$all
      paste(res_lines, collapse = "\n")
    })

    output$code_text_display <- shiny::renderText({
      generated_code_reactive()
    })

    output$dl_code_script <- shiny::downloadHandler(
      filename = function() {
        paste0("analisis_walkability_", input$city_choice, "_", format(Sys.time(), "%Y%m%d_%H%M%S"), ".R")
      },
      content = function(file) {
        cat(generated_code_reactive(), file = file)
      }
    )
  }
}

utils::globalVariables(c("streets_cusco", "streets_lima", "streets_arequipa"))
