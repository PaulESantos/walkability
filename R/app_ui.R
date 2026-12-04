.create_walk_app_ui <- function(has_initial_net = FALSE, initial_lang = "es") {
  if (is.null(initial_lang) || !initial_lang %in% c("es", "en")) initial_lang <- "es"

  theme <- bslib::bs_theme(
    version = 5,
    bg = "#F8F7F4",
    fg = "#161C22",
    primary = "#161C22",
    secondary = "#546270",
    success = "#1E6B52",
    info = "#2C5282",
    warning = "#E27D18",
    danger = "#C93B2B",
    base_font = bslib::font_google("Plus Jakarta Sans"),
    heading_font = bslib::font_google("Plus Jakarta Sans"),
    code_font = bslib::font_google("JetBrains Mono")
  )

  # Compact metric component. bslib::value_box reserves a large showcase area
  # that is useful for dashboards, but disproportionate in a map workbench.
  .metric_card <- function(title, output_id, accent = "amber") {
    shiny::tags$div(
      class = paste("walk-metric-card", paste0("walk-metric-card--", accent)),
      shiny::tags$div(class = "walk-metric-card__title", title),
      shiny::tags$div(
        class = "walk-metric-card__value",
        shiny::textOutput(output_id, inline = TRUE)
      )
    )
  }

  bslib::page_navbar(
    title = shiny::div(
      class = "walk-brand-container",
      shiny::tags$span(class = "walk-brand-mark"),
      shiny::tags$div(
        class = "walk-brand-copy",
        shiny::tags$span(class = "walk-brand-title", "walkability"),
        shiny::tags$span(id = "i18n_nav_subtitle", class = "walk-brand-subtitle", .app_i18n("nav_subtitle", initial_lang))
      )
    ),
    header = shiny::tagList(
      shiny::tags$head(
        # Preconnect and load distinct typographic pairing: Plus Jakarta Sans & JetBrains Mono
        shiny::tags$link(rel = "preconnect", href = "https://fonts.googleapis.com"),
        shiny::tags$link(rel = "preconnect", href = "https://fonts.gstatic.com", crossorigin = NA),
        shiny::tags$link(rel = "stylesheet", href = "https://fonts.googleapis.com/css2?family=JetBrains+Mono:wght@400;500;600;700&family=Plus+Jakarta+Sans:wght@400;500;600;700;800&display=swap"),
        # KaTeX for instant, reliable LaTeX math rendering
        shiny::tags$link(rel = "stylesheet", href = "https://cdn.jsdelivr.net/npm/katex@0.16.11/dist/katex.min.css"),
        shiny::tags$script(defer = NA, src = "https://cdn.jsdelivr.net/npm/katex@0.16.11/dist/katex.min.js"),
        shiny::tags$script(defer = NA, src = "https://cdn.jsdelivr.net/npm/katex@0.16.11/dist/contrib/auto-render.min.js"),
        # Scoped KaTeX rendering strictly on documentation accordions
        shiny::tags$script(shiny::HTML("
          function typesetWalkabilityMath() {
            if (!window.renderMathInElement) return;
            var containers = document.querySelectorAll('.accordion-body, .walk-doc-math');
            containers.forEach(function(el) {
              renderMathInElement(el, {
                delimiters: [
                  {left: '$$', right: '$$', display: true},
                  {left: '$', right: '$', display: false}
                ],
                ignoredTags: ['script', 'noscript', 'style', 'textarea', 'pre', 'code'],
                throwOnError: false
              });
            });
          }
          document.addEventListener('DOMContentLoaded', function() {
            window.setTimeout(typesetWalkabilityMath, 250);
            classifyWalkabilityLayouts();
          });
          $(document).on('shown.bs.collapse shown.bs.tab', function() {
            window.setTimeout(typesetWalkabilityMath, 80);
            classifyWalkabilityLayouts();
          });

          // Give the application shell and the contextual tool panel distinct
          // roles.  bslib renders both as sidebar layouts, but they should not
          // look like two independent windows nested inside one another.
          function classifyWalkabilityLayouts() {
            var layouts = document.querySelectorAll('.bslib-sidebar-layout');
            layouts.forEach(function(layout, index) {
              layout.classList.toggle('walk-app-shell', index === 0);
              layout.classList.toggle('walk-module-shell', index > 0);
            });
          }

          // Bilingual Live DOM updater handler
          if (window.Shiny) {
            Shiny.addCustomMessageHandler('update-walkability-i18n', function(message) {
              if (!message || !message.elements) return;
              for (var id in message.elements) {
                var el = document.getElementById(id);
                if (el) {
                  el.innerHTML = message.elements[id];
                }
              }
              if (typeof typesetWalkabilityMath === 'function') {
                typesetWalkabilityMath();
              }
            });
          }

          function copyCodeToClipboard() {
            var el = document.getElementById('code_text_display');
            if (!el) return;
            var text = el.innerText || el.textContent;
            if (navigator.clipboard && window.isSecureContext) {
              navigator.clipboard.writeText(text).then(function() {
                if (window.Shiny) Shiny.setInputValue('code_copied_trigger', Math.random());
              });
            } else {
              var textArea = document.createElement('textarea');
              textArea.value = text;
              textArea.style.position = 'fixed';
              textArea.style.left = '-999999px';
              document.body.appendChild(textArea);
              textArea.focus();
              textArea.select();
              try {
                document.execCommand('copy');
                if (window.Shiny) Shiny.setInputValue('code_copied_trigger', Math.random());
              } catch (err) {
                console.error('Error al copiar c\u00f3digo:', err);
              }
              document.body.removeChild(textArea);
            }
          }
        ")),
        shiny::tags$style(shiny::HTML("
          /* ==========================================================================
             WALKABILITY ARCHITECTURAL & CARTOGRAPHIC DESIGN SYSTEM
             ========================================================================== */
          :root {
            --geo-ink: #161C22;
            --geo-ink-light: #2A333C;
            --geo-stone: #F5F3EF;
            --geo-stone-card: #FFFFFF;
            --geo-stone-muted: #EAE6DF;
            --geo-border: #E2DFD7;
            --geo-border-strong: #CCD2D8;
            --geo-slate: #546270;
            --geo-slate-light: #73808D;
            --geo-amber: #E27D18;
            --geo-amber-hover: #C96C10;
            --geo-amber-active: #B05B0A;
            --geo-amber-tint: rgba(226, 125, 24, 0.08);
            --geo-spruce: #1E6B52;
            --geo-spruce-tint: rgba(30, 107, 82, 0.08);
            --geo-vermilion: #C93B2B;
            --geo-vermilion-tint: rgba(201, 59, 43, 0.08);
            --geo-radius: 4px;
          }

          body {
            font-family: 'Plus Jakarta Sans', -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif !important;
            color: var(--geo-ink) !important;
            background-color: var(--geo-stone) !important;
            -webkit-font-smoothing: antialiased;
            -moz-osx-font-smoothing: grayscale;
          }

          /* --- Brand & Navbar --- */
          .navbar {
            background-color: #FFFFFF !important;
            border-bottom: 1px solid var(--geo-border) !important;
            padding: 0.55rem 1.25rem !important;
            box-shadow: none !important;
          }

          .walk-brand-container {
            display: inline-flex;
            align-items: center;
            gap: 10px;
          }

          .walk-brand-copy {
            display: flex;
            flex-direction: column;
            align-items: flex-start;
            gap: 1px;
            line-height: 1;
          }

          .walk-brand-mark {
            width: 10px;
            height: 10px;
            background-color: var(--geo-amber);
            border-radius: 2px;
            display: inline-block;
            box-shadow: 0 0 0 2px rgba(226, 125, 24, 0.2);
          }

          .walk-brand-title {
            font-size: 1.15rem !important;
            font-weight: 750 !important;
            color: var(--geo-ink) !important;
            letter-spacing: -0.03em !important;
            text-transform: lowercase;
          }

          .walk-brand-subtitle {
            font-size: 0.68rem !important;
            font-weight: 500 !important;
            color: var(--geo-slate) !important;
            border-left: 0;
            padding-left: 0;
            letter-spacing: -0.01em;
          }

          .navbar-nav .nav-link {
            font-size: 0.85rem !important;
            font-weight: 550 !important;
            color: var(--geo-slate) !important;
            padding: 0.45rem 0.8rem !important;
            border-radius: var(--geo-radius) !important;
            transition: all 0.15s ease-in-out !important;
            margin-right: 3px;
          }

          .navbar-nav .nav-link:hover {
            color: var(--geo-ink) !important;
            background-color: var(--geo-stone) !important;
          }

          .navbar-nav .nav-link.active {
            color: var(--geo-ink) !important;
            background-color: var(--geo-stone) !important;
            font-weight: 650 !important;
            box-shadow: inset 0 -2px 0 var(--geo-amber) !important;
          }

          .navbar .shiny-input-container,
          .navbar .selectize-control {
            margin-bottom: 0 !important;
          }

          .navbar .selectize-input {
            background: #FFFFFF !important;
            border: 1px solid var(--geo-border) !important;
            border-radius: var(--geo-radius) !important;
            padding: 4px 10px !important;
            font-size: 0.82rem !important;
            min-height: 28px !important;
            line-height: 1.3 !important;
            box-shadow: none !important;
          }

          .navbar .walk-stop-button {
            width: 34px;
            min-width: 34px;
            padding: 0.28rem !important;
          }

          /* --- Sidebar Styling --- */
          .bslib-sidebar-layout > .sidebar,
          .sidebar {
            background-color: #FAFAF8 !important;
            border-right: 1px solid var(--geo-border) !important;
            padding: 1.25rem 1rem !important;
          }

          .sidebar-title {
            font-size: 0.85rem !important;
            font-weight: 700 !important;
            color: var(--geo-ink) !important;
            letter-spacing: -0.01em !important;
            border-bottom: 1px solid var(--geo-border) !important;
            padding-bottom: 8px !important;
            margin-bottom: 12px !important;
          }

          /* --- Workspace hierarchy ------------------------------------------------
             The network configuration is persistent application context. Each
             tab's controls are contextual tools, not a second application shell.
             Flattening these two bslib layouts removes the visual nesting effect
             while keeping the existing inputs and interactions.
          ------------------------------------------------------------------------- */
          .walk-app-shell {
            background: var(--geo-stone) !important;
          }

          .walk-app-shell > .sidebar {
            background: #202A33 !important;
            border-right: 0 !important;
            box-shadow: inset -1px 0 0 rgba(255,255,255,0.08) !important;
            padding: 1.35rem 1rem 1.5rem !important;
          }

          .walk-app-shell > .sidebar .sidebar-title,
          .walk-app-shell > .sidebar .form-label,
          .walk-app-shell > .sidebar .control-label,
          .walk-app-shell > .sidebar .form-check-label {
            color: #F6F4EF !important;
          }

          .walk-app-shell > .sidebar .sidebar-title {
            border-color: rgba(255,255,255,0.16) !important;
            font-size: 0.9rem !important;
          }

          .walk-app-shell > .sidebar hr,
          .walk-app-shell > .sidebar .walk-sidebar-footer {
            border-color: rgba(255,255,255,0.14) !important;
          }

          .walk-app-shell > .sidebar .walk-sidebar-footer,
          .walk-app-shell > .sidebar .walk-subpanel small {
            color: #BEC7CE !important;
          }

          .walk-app-shell > .sidebar .walk-subpanel {
            background: rgba(255,255,255,0.06) !important;
            border-left-color: var(--geo-amber) !important;
          }

          .walk-app-shell > .main {
            padding: 1.25rem 1.5rem 1.75rem !important;
            background: var(--geo-stone) !important;
          }

          .walk-module-shell {
            background: transparent !important;
            border: 0 !important;
            gap: 1.25rem !important;
          }

          .walk-module-shell > .sidebar {
            background: transparent !important;
            border-right: 1px solid var(--geo-border) !important;
            padding: 0.35rem 1.25rem 0.5rem 0 !important;
          }

          .walk-module-shell > .sidebar .sidebar-title {
            font-size: 1.05rem !important;
            padding-bottom: 0.7rem !important;
            margin-bottom: 1rem !important;
          }

          .walk-module-shell > .main {
            min-width: 0;
            padding: 0 !important;
          }

          .walk-module-shell .card {
            border-radius: 8px !important;
            box-shadow: 0 8px 24px rgba(22, 28, 34, 0.055) !important;
          }

          .walk-module-shell .card-header {
            background: #FFFFFF !important;
            padding: 0.9rem 1.1rem !important;
          }

          .walk-module-shell .accordion-item {
            background: #FFFFFF !important;
            margin-top: 0.75rem !important;
          }

          @media (max-width: 991.98px) {
            .walk-app-shell > .main {
              padding: 1rem !important;
            }

            .walk-app-shell > .sidebar {
              background: #202A33 !important;
            }

            .walk-module-shell > .sidebar {
              border-right: 0 !important;
              border-bottom: 1px solid var(--geo-border) !important;
              padding: 0 0 1rem !important;
              margin-bottom: 1rem !important;
            }
          }

          /* The persistent network rail and the analysis workspace stay on the
             same light surface. Contrast comes from typography and spacing, not
             from a dark panel that makes form controls hard to scan. */
          .walk-app-shell > .sidebar {
            background: #FFFFFF !important;
            border-right: 1px solid var(--geo-border) !important;
            box-shadow: none !important;
          }

          .walk-app-shell > .sidebar .sidebar-title,
          .walk-app-shell > .sidebar .form-label,
          .walk-app-shell > .sidebar .control-label,
          .walk-app-shell > .sidebar .form-check-label {
            color: var(--geo-ink) !important;
          }

          .walk-app-shell > .sidebar .sidebar-title,
          .walk-app-shell > .sidebar hr,
          .walk-app-shell > .sidebar .walk-sidebar-footer {
            border-color: var(--geo-border) !important;
          }

          .walk-app-shell > .sidebar .walk-sidebar-footer,
          .walk-app-shell > .sidebar .walk-subpanel small {
            color: var(--geo-slate) !important;
          }

          .walk-app-shell > .sidebar .walk-subpanel {
            background: var(--geo-amber-tint) !important;
          }

          /* Network setup is a compact form, not a series of isolated cards.
             Keep related controls close and make separators do only one job. */
          .walk-app-shell > .sidebar {
            padding: 1rem !important;
            gap: 0 !important;
          }

          .walk-app-shell > .sidebar .shiny-input-container,
          .walk-app-shell > .sidebar .form-group {
            margin-bottom: 0.7rem !important;
          }

          .walk-app-shell > .sidebar hr {
            margin: 0.75rem 0 !important;
          }

          .walk-app-shell > .sidebar .checkbox {
            margin: 0.15rem 0 0.6rem !important;
          }

          .walk-app-shell > .sidebar .walk-subpanel {
            padding: 0.7rem 0.75rem !important;
            margin: 0.1rem 0 0.7rem !important;
          }

          .walk-app-shell > .sidebar .walk-subpanel .shiny-input-container {
            margin-bottom: 0.55rem !important;
          }

          .walk-app-shell > .sidebar .walk-sidebar-footer {
            margin-top: 0.75rem !important;
            padding-top: 0.75rem !important;
          }

          /* A real workspace grid replaces the per-tab bslib sidebar layouts.
             Controls, map, and disclosures are siblings in one composition. */
          .walk-analysis-workspace {
            display: flex;
            align-items: flex-start;
            gap: 1.75rem;
            width: 100%;
          }

          .walk-analysis-controls {
            flex: 0 0 290px;
            min-width: 0;
            padding: 0.35rem 1.5rem 1rem 0;
            border-right: 1px solid var(--geo-border);
          }

          .walk-analysis-content {
            flex: 1 1 0;
            min-width: 0;
            display: flex;
            flex-direction: column;
            gap: 1rem;
          }

          .walk-panel-title {
            color: var(--geo-ink);
            font-size: 1.05rem;
            font-weight: 700;
            letter-spacing: -0.025em;
            padding-bottom: 0.8rem;
            margin-bottom: 1.15rem;
            border-bottom: 1px solid var(--geo-border);
          }

          .walk-analysis-content > .card {
            min-width: 0;
          }

          .walk-analysis-content > .accordion {
            min-width: 0;
          }

          /* Compact metric cards keep labels and values proportional to their
             content. They intentionally replace bslib value boxes in the map
             workbench, where large showcase icons waste vertical space. */
          .walk-metric-card {
            min-height: 0;
            padding: 0.7rem 0.8rem;
            border: 1px solid var(--geo-border);
            border-left: 3px solid var(--geo-amber);
            border-radius: 6px;
            background: #FFFFFF;
            box-shadow: 0 1px 2px rgba(22, 28, 34, 0.035);
          }

          .walk-metric-card--slate { border-left-color: var(--geo-slate); }
          .walk-metric-card--spruce { border-left-color: var(--geo-spruce); }
          .walk-metric-card--vermilion { border-left-color: var(--geo-vermilion); }

          .walk-metric-card__title {
            color: var(--geo-slate);
            font-size: 0.72rem;
            font-weight: 650;
            line-height: 1.25;
            margin-bottom: 0.2rem;
          }

          .walk-metric-card__value {
            color: var(--geo-ink);
            font-family: 'JetBrains Mono', Consolas, monospace;
            font-size: 1.05rem;
            font-weight: 700;
            line-height: 1.2;
            overflow-wrap: anywhere;
          }

          .walk-analysis-controls .walk-metric-card {
            margin-bottom: 0.45rem;
          }

          /* Simulation results belong to the map they describe, not to the
             configuration column.  This compact strip keeps all four metrics
             visible without creating a tall stack of status cards. */
          .walk-scenario-metrics {
            display: grid;
            grid-template-columns: repeat(4, minmax(0, 1fr));
            gap: 0.75rem;
          }

          .walk-scenario-metrics .bslib-value-box,
          .walk-scenario-metrics .value-box {
            min-height: 0 !important;
            height: auto !important;
            margin: 0 !important;
            padding: 0.7rem 0.8rem !important;
            overflow: visible !important;
          }

          .walk-scenario-metrics .value-box-showcase,
          .walk-scenario-metrics .showcase {
            display: none !important;
          }

          .walk-scenario-metrics .value-box-title,
          .walk-scenario-metrics .value-box-area span[id^=\"i18n_box\"] {
            display: block;
            font-size: 0.69rem !important;
            line-height: 1.25 !important;
            white-space: normal !important;
            word-break: normal !important;
          }

          .walk-scenario-metrics .value-box-value,
          .walk-scenario-metrics .shiny-text-output {
            font-size: 1rem !important;
            line-height: 1.2 !important;
            white-space: normal !important;
            overflow-wrap: anywhere;
          }

          .walk-scenario-metrics .walk-metric-card {
            min-width: 0;
          }

          .walk-analysis-controls .bslib-value-box,
          .walk-analysis-controls .value-box {
            background: var(--geo-stone-card) !important;
            min-height: 0 !important;
            height: auto !important;
            padding: 0.6rem 0.7rem !important;
            margin-bottom: 0.45rem !important;
            display: block !important;
            overflow: visible !important;
          }

          .walk-analysis-controls .bslib-value-box .value-box-showcase,
          .walk-analysis-controls .bslib-value-box .showcase {
            display: none !important;
          }

          .walk-analysis-controls .bslib-value-box .value-box-area {
            display: block !important;
            width: 100% !important;
            min-width: 0 !important;
          }

          .walk-analysis-controls .bslib-value-box .value-box-title,
          .walk-analysis-controls .bslib-value-box .value-box-area span[id^=\"i18n_box\"] {
            font-size: 0.68rem !important;
            line-height: 1.2 !important;
            margin-bottom: 0.12rem !important;
            white-space: normal !important;
            overflow-wrap: normal !important;
            word-break: normal !important;
          }

          .walk-analysis-controls .bslib-value-box .value-box-value,
          .walk-analysis-controls .bslib-value-box .shiny-text-output {
            font-size: 1.05rem !important;
            line-height: 1.15 !important;
            white-space: nowrap !important;
          }

          @media (max-width: 991.98px) {
            .walk-analysis-workspace {
              display: block;
            }

            .walk-analysis-controls {
              border-right: 0;
              border-bottom: 1px solid var(--geo-border);
              padding: 0 0 1rem;
              margin-bottom: 1rem;
            }

            .walk-analysis-content > .card,
            .walk-analysis-content > .accordion {
              margin-bottom: 1rem;
            }

            .walk-scenario-metrics {
              grid-template-columns: repeat(2, minmax(0, 1fr));
            }
          }

          @media (max-width: 575.98px) {
            .walk-scenario-metrics {
              grid-template-columns: 1fr;
            }
          }

          .walk-subpanel {
            padding: 10px 12px;
            margin-top: -6px;
            margin-bottom: 12px;
            background-color: var(--geo-amber-tint);
            border-left: 3px solid var(--geo-amber);
            border-radius: var(--geo-radius);
          }

          .walk-sidebar-footer {
            font-size: 0.72rem;
            color: var(--geo-slate-light);
            border-top: 1px solid var(--geo-border);
            padding-top: 10px;
            margin-top: 14px;
            line-height: 1.45;
          }

          /* --- Network Status Telemetry Card --- */
          .walk-network-card {
            background-color: #FFFFFF;
            border: 1px solid var(--geo-border);
            border-radius: var(--geo-radius);
            padding: 10px 12px;
            margin-top: 10px;
            margin-bottom: 12px;
            box-shadow: 0 1px 3px rgba(0, 0, 0, 0.04);
            transition: all 0.15s ease-in-out;
          }

          .walk-network-card:hover {
            box-shadow: 0 2px 6px rgba(0, 0, 0, 0.07);
          }

          .walk-network-card-active {
            border-left: 3px solid var(--geo-spruce) !important;
          }

          .walk-network-card-warning {
            border-left: 3px solid var(--geo-amber) !important;
            background-color: #FFFDF9;
          }

          .walk-network-card-danger {
            border-left: 3px solid var(--geo-vermilion) !important;
            background-color: #FFF9F9;
          }

          .walk-network-card-header {
            display: flex;
            align-items: center;
            justify-content: space-between;
            margin-bottom: 8px;
            padding-bottom: 6px;
            border-bottom: 1px solid rgba(226, 223, 215, 0.6);
          }

          .walk-network-card-title {
            font-size: 0.8rem;
            font-weight: 700;
            color: var(--geo-ink);
            letter-spacing: -0.01em;
          }

          .walk-status-dot {
            width: 7px;
            height: 7px;
            border-radius: 50%;
            display: inline-block;
          }

          .walk-status-dot-active {
            background-color: var(--geo-spruce);
            box-shadow: 0 0 0 2px var(--geo-spruce-tint);
          }

          .walk-status-dot-warning {
            background-color: var(--geo-amber);
            box-shadow: 0 0 0 2px var(--geo-amber-tint);
          }

          .walk-status-dot-danger {
            background-color: var(--geo-vermilion);
            box-shadow: 0 0 0 2px var(--geo-vermilion-tint);
          }

          .walk-badge-crs {
            font-family: 'JetBrains Mono', monospace;
            font-size: 0.68rem;
            font-weight: 600;
            color: var(--geo-slate);
            background: var(--geo-stone);
            border: 1px solid var(--geo-border);
            padding: 1px 6px;
            border-radius: 3px;
          }

          .walk-network-metrics-grid {
            display: grid;
            grid-template-columns: repeat(3, 1fr);
            gap: 4px;
            background: var(--geo-stone);
            border-radius: var(--geo-radius);
            padding: 8px 4px;
            text-align: center;
            margin-bottom: 6px;
          }

          .walk-metric-cell {
            padding: 0 2px;
          }

          .walk-metric-cell:not(:last-child) {
            border-right: 1px solid var(--geo-border);
          }

          .walk-metric-num {
            font-family: 'JetBrains Mono', monospace;
            font-size: 0.88rem;
            font-weight: 700;
            color: var(--geo-ink);
            line-height: 1.15;
          }

          .walk-metric-lbl {
            font-size: 0.64rem;
            font-weight: 650;
            color: var(--geo-slate);
            text-transform: uppercase;
            letter-spacing: 0.03em;
            margin-top: 2px;
          }

          .walk-network-card-footer {
            font-size: 0.72rem;
            color: var(--geo-slate);
            line-height: 1.35;
            display: flex;
            align-items: center;
          }

          /* --- Form Controls & Inputs --- */
          .form-label,
          .control-label {
            font-size: 0.8rem !important;
            font-weight: 600 !important;
            color: var(--geo-ink-light) !important;
            margin-bottom: 4px !important;
          }

          .form-control,
          .form-select,
          .selectize-input {
            border: 1px solid var(--geo-border-strong) !important;
            border-radius: var(--geo-radius) !important;
            font-size: 0.84rem !important;
            background-color: #FFFFFF !important;
            color: var(--geo-ink) !important;
            box-shadow: none !important;
            transition: border-color 0.15s ease, box-shadow 0.15s ease !important;
          }

          .form-control:focus,
          .form-select:focus,
          .selectize-input.focus {
            border-color: var(--geo-amber) !important;
            box-shadow: 0 0 0 2px var(--geo-amber-tint) !important;
          }

          /* --- Ion Slider --- */
          .irs--shiny .irs-bar {
            background: var(--geo-amber) !important;
            border-top: 1px solid var(--geo-amber) !important;
            border-bottom: 1px solid var(--geo-amber) !important;
          }

          .irs--shiny .irs-single,
          .irs--shiny .irs-from,
          .irs--shiny .irs-to {
            background: var(--geo-ink) !important;
            font-family: 'JetBrains Mono', monospace !important;
            font-size: 0.75rem !important;
            border-radius: 2px !important;
          }

          .irs--shiny .irs-handle {
            border: 2px solid var(--geo-amber) !important;
            background-color: #FFFFFF !important;
            box-shadow: 0 1px 3px rgba(0,0,0,0.15) !important;
          }

          /* --- Buttons --- */
          .btn {
            border-radius: var(--geo-radius) !important;
            font-size: 0.82rem !important;
            font-weight: 600 !important;
            letter-spacing: -0.01em !important;
            transition: all 0.15s ease !important;
          }

          .btn-primary {
            background-color: var(--geo-amber) !important;
            border-color: var(--geo-amber) !important;
            color: #FFFFFF !important;
            box-shadow: 0 1px 2px rgba(226, 125, 24, 0.2) !important;
          }

          .btn-primary:hover,
          .btn-primary:focus {
            background-color: var(--geo-amber-hover) !important;
            border-color: var(--geo-amber-hover) !important;
            color: #FFFFFF !important;
          }

          .btn-primary:active {
            background-color: var(--geo-amber-active) !important;
            border-color: var(--geo-amber-active) !important;
          }

          .btn-secondary {
            background-color: var(--geo-slate) !important;
            border-color: var(--geo-slate) !important;
            color: #FFFFFF !important;
          }

          .btn-secondary:hover {
            background-color: var(--geo-ink-light) !important;
            border-color: var(--geo-ink-light) !important;
          }

          .btn-success {
            background-color: var(--geo-spruce) !important;
            border-color: var(--geo-spruce) !important;
            color: #FFFFFF !important;
          }

          .btn-success:hover {
            background-color: #175440 !important;
            border-color: #175440 !important;
          }

          .btn-danger {
            background-color: var(--geo-vermilion) !important;
            border-color: var(--geo-vermilion) !important;
            color: #FFFFFF !important;
          }

          .btn-danger:hover {
            background-color: #A82E20 !important;
            border-color: #A82E20 !important;
          }

          .btn-warning {
            background-color: var(--geo-amber) !important;
            border-color: var(--geo-amber) !important;
            color: #FFFFFF !important;
          }

          .btn-warning:hover {
            background-color: var(--geo-amber-hover) !important;
            border-color: var(--geo-amber-hover) !important;
            color: #FFFFFF !important;
          }

          .btn-outline-primary {
            border-color: var(--geo-ink) !important;
            color: var(--geo-ink) !important;
            background: transparent !important;
          }

          .btn-outline-primary:hover {
            background-color: var(--geo-ink) !important;
            color: #FFFFFF !important;
          }

          .btn-outline-secondary {
            border-color: var(--geo-border-strong) !important;
            color: var(--geo-slate) !important;
            background: transparent !important;
          }

          .btn-outline-secondary:hover {
            background-color: var(--geo-stone-muted) !important;
            color: var(--geo-ink) !important;
          }

          .btn-outline-danger {
            border-color: var(--geo-vermilion) !important;
            color: var(--geo-vermilion) !important;
            background: transparent !important;
          }

          .btn-outline-danger:hover {
            background-color: var(--geo-vermilion) !important;
            color: #FFFFFF !important;
          }

          /* --- Architectural Telemetry Cards (Value Boxes) --- */
          .bslib-value-box,
          .value-box {
            background-color: #FFFFFF !important;
            border: 1px solid var(--geo-border) !important;
            border-radius: var(--geo-radius) !important;
            box-shadow: 0 1px 2px rgba(0,0,0,0.03) !important;
            padding: 0.75rem 1rem !important;
            margin-bottom: 0.65rem !important;
            position: relative !important;
            overflow: hidden !important;
          }

          .bslib-value-box::before {
            content: '';
            position: absolute;
            top: 0;
            left: 0;
            bottom: 0;
            width: 3px;
            background-color: var(--geo-slate);
          }

          .bslib-value-box.bg-primary::before,
          .bslib-value-box[class*=\"primary\"]::before {
            background-color: var(--geo-amber) !important;
          }

          .bslib-value-box.bg-secondary::before,
          .bslib-value-box[class*=\"secondary\"]::before {
            background-color: var(--geo-slate) !important;
          }

          .bslib-value-box.bg-success::before,
          .bslib-value-box[class*=\"success\"]::before {
            background-color: var(--geo-spruce) !important;
          }

          .bslib-value-box.bg-warning::before,
          .bslib-value-box[class*=\"warning\"]::before {
            background-color: var(--geo-amber) !important;
          }

          .bslib-value-box.bg-danger::before,
          .bslib-value-box[class*=\"danger\"]::before {
            background-color: var(--geo-vermilion) !important;
          }

          .bslib-value-box .value-box-title,
          .bslib-value-box .value-box-area span[id^=\"i18n_box\"] {
            font-size: 0.72rem !important;
            font-weight: 600 !important;
            color: var(--geo-slate) !important;
            text-transform: none !important;
            letter-spacing: 0.01em !important;
            margin-bottom: 2px !important;
          }

          .bslib-value-box .value-box-value,
          .bslib-value-box .shiny-text-output {
            font-family: 'JetBrains Mono', Consolas, monospace !important;
            font-size: 1.45rem !important;
            font-weight: 700 !important;
            color: var(--geo-ink) !important;
            letter-spacing: -0.03em !important;
            line-height: 1.2 !important;
          }

          .bslib-value-box .value-box-showcase,
          .bslib-value-box .showcase {
            color: var(--geo-slate-light) !important;
            opacity: 0.45 !important;
          }

          /* --- Map Container & Cards --- */
          .card {
            border: 1px solid var(--geo-border) !important;
            border-radius: var(--geo-radius) !important;
            background-color: #FFFFFF !important;
            box-shadow: 0 1px 2px rgba(0,0,0,0.03) !important;
          }

          .card-header {
            background-color: #FAFAF8 !important;
            border-bottom: 1px solid var(--geo-border) !important;
            padding: 0.65rem 1rem !important;
            font-size: 0.85rem !important;
            font-weight: 650 !important;
            color: var(--geo-ink) !important;
          }

          /* --- Accordions (Methodology & Documentation) --- */
          .accordion-item {
            border: 1px solid var(--geo-border) !important;
            border-radius: var(--geo-radius) !important;
            margin-top: 10px !important;
            overflow: hidden !important;
          }

          .accordion-button {
            background-color: #FAFAF8 !important;
            color: var(--geo-ink) !important;
            font-size: 0.84rem !important;
            font-weight: 600 !important;
            padding: 0.75rem 1rem !important;
            box-shadow: none !important;
          }

          .accordion-button:not(.collapsed) {
            background-color: var(--geo-stone-muted) !important;
            color: var(--geo-ink) !important;
            font-weight: 650 !important;
            border-left: 3px solid var(--geo-amber) !important;
          }

          .accordion-body {
            background-color: #FFFFFF !important;
            padding: 1.25rem 1.5rem !important;
            font-size: 0.88rem !important;
            line-height: 1.65 !important;
            color: var(--geo-ink-light) !important;
          }

          .accordion-body p,
          .accordion-body ul,
          .accordion-body ol {
            max-width: 75ch !important;
          }

          .accordion-body h5 {
            font-size: 1.05rem !important;
            font-weight: 700 !important;
            color: var(--geo-ink) !important;
            margin-bottom: 0.75rem !important;
          }

          .accordion-body h6 {
            font-size: 0.9rem !important;
            font-weight: 650 !important;
            color: var(--geo-slate) !important;
            margin-top: 1rem !important;
            margin-bottom: 0.5rem !important;
          }

          /* --- Morph Legend Box --- */
          .morph-legend-box {
            background: #FFFFFF !important;
            border: 1px solid var(--geo-border) !important;
            border-radius: var(--geo-radius) !important;
            padding: 10px 12px !important;
            box-shadow: none !important;
          }

          /* --- Code Display Terminal --- */
          pre#code_text_display,
          #code_text_display {
            background-color: #12161A !important;
            color: #E6EDF3 !important;
            border: 1px solid #28333E !important;
            border-radius: var(--geo-radius) !important;
            padding: 18px 20px !important;
            font-family: 'JetBrains Mono', Consolas, Monaco, monospace !important;
            font-size: 0.84rem !important;
            line-height: 1.6 !important;
            max-height: 580px !important;
            overflow-x: auto !important;
            overflow-y: auto !important;
            white-space: pre !important;
            display: block !important;
          }

          pre#code_text_display *,
          #code_text_display * {
            color: #E6EDF3 !important;
            background-color: transparent !important;
            font-family: inherit !important;
          }

          /* --- Tables --- */
          .table {
            font-size: 0.82rem !important;
            color: var(--geo-ink) !important;
          }

          .table th {
            font-weight: 650 !important;
            color: var(--geo-slate) !important;
            border-bottom: 2px solid var(--geo-border) !important;
            background-color: #FAFAF8 !important;
            padding: 6px 10px !important;
          }

          .table td {
            padding: 6px 10px !important;
            border-bottom: 1px solid var(--geo-border) !important;
            font-family: 'JetBrains Mono', monospace !important;
            font-size: 0.8rem !important;
          }
        "))
      )
    ),
    theme = theme,
    fillable = TRUE,
    navbar_options = bslib::navbar_options(collapsible = TRUE),

    # Sidebar global para seleccion de red
    sidebar = bslib::sidebar(
      title = shiny::span(id = "i18n_sidebar_net_title", .app_i18n("sidebar_net_title", initial_lang)),
      width = 300,
      shiny::selectInput(
        inputId = "city_choice",
        label = .app_i18n("city_choice_label", initial_lang),
        choices = stats::setNames(
          c("cusco", "lima", "arequipa", "custom"),
          c(
            .app_i18n("city_cusco", initial_lang),
            .app_i18n("city_lima", initial_lang),
            .app_i18n("city_arequipa", initial_lang),
            .app_i18n("city_custom", initial_lang)
          )
        ),
        selected = "cusco"
      ),
      shiny::conditionalPanel(
        condition = "input.city_choice == 'custom'",
        shiny::fileInput(
          inputId = "user_file",
          label = shiny::span(id = "i18n_user_file_label", .app_i18n("user_file_label", initial_lang)),
          multiple = TRUE,
          accept = c(".gpkg", ".geojson", ".json", ".zip", ".shp", ".dbf", ".shx", ".prj")
        ),
        shiny::textInput(
          inputId = "custom_crs",
          label = .app_i18n("custom_crs_label", initial_lang),
          value = "auto",
          placeholder = .app_i18n("custom_crs_placeholder", initial_lang)
        ),
        shiny::tags$small(
          id = "i18n_custom_crs_help",
          style = "font-size: 0.76rem; color: #6c757d; display: block; margin-top: -6px; margin-bottom: 8px;",
          .app_i18n("custom_crs_help", initial_lang)
        )
      ),
      shiny::hr(),
      shiny::numericInput(
        inputId = "param_speed",
        label = .app_i18n("param_speed_label", initial_lang),
        value = 4.5,
        min = 2.0,
        max = 8.0,
        step = 0.5
      ),
      shiny::checkboxInput(
        inputId = "param_repair",
        label = .app_i18n("param_repair_label", initial_lang),
        value = TRUE
      ),
      shiny::conditionalPanel(
        condition = "input.param_repair == true",
        shiny::tags$div(
          class = "walk-subpanel",
          shiny::checkboxInput(
            inputId = "param_planarize",
            label = .app_i18n("param_planarize_label", initial_lang),
            value = TRUE
          ),
          shiny::numericInput(
            inputId = "param_snap_tol",
            label = .app_i18n("param_snap_tol_label", initial_lang),
            value = 2.0,
            min = 0.0,
            max = 50.0,
            step = 0.5
          ),
          shiny::tags$small(
            id = "i18n_param_snap_tol_help",
            style = "font-size: 0.75rem; color: #546270; display: block; margin-top: -4px;",
            .app_i18n("param_snap_tol_help", initial_lang)
          )
        )
      ),
      shiny::selectInput(
        inputId = "param_components",
        label = .app_i18n("param_components_label", initial_lang),
        choices = stats::setNames(
          c("all", "largest"),
          c(
            .app_i18n("comp_all", initial_lang),
            .app_i18n("comp_largest", initial_lang)
          )
        ),
        selected = "all"
      ),
      shiny::uiOutput("network_status_badge"),
      shiny::downloadButton(
        outputId = "dl_net_edges",
        label = shiny::span(id = "i18n_dl_net_edges", .app_i18n("dl_net_edges_label", initial_lang)),
        class = "btn-sm btn-outline-secondary w-100 mt-2",
        icon = shiny::icon("download")
      ),
      shiny::tags$div(
        class = "walk-sidebar-footer",
        shiny::tags$p(id = "i18n_sidebar_footer_rust", .app_i18n("sidebar_footer_rust", initial_lang)),
        shiny::tags$p(id = "i18n_sidebar_footer_mapgl", .app_i18n("sidebar_footer_mapgl", initial_lang))
      ),
    ),

    # 1. PESTANA: ALCANCE PEATONAL
    bslib::nav_panel(
      title = shiny::span(id = "i18n_tab_reach", .app_i18n("tab_reach", initial_lang)),
      value = "tab_reach",
      shiny::tags$div(
        class = "walk-analysis-workspace",
        shiny::tags$aside(
          class = "walk-analysis-controls",
          shiny::tags$div(class = "walk-panel-title", shiny::span(id = "i18n_sidebar_reach_title", .app_i18n("sidebar_reach_title", initial_lang))),
          shiny::sliderInput(
            inputId = "reach_time_min",
            label = .app_i18n("reach_time_label", initial_lang),
            min = 2,
            max = 20,
            value = 10,
            step = 1
          ),
          shiny::actionButton(
            inputId = "btn_calc_reach",
            label = shiny::span(id = "i18n_btn_calc_reach", .app_i18n("btn_calc_reach", initial_lang)),
            class = "btn-primary w-100",
            icon = shiny::icon("play")
          ),
          shiny::downloadButton(
            outputId = "dl_reach_sf",
            label = shiny::span(id = "i18n_dl_reach_sf", .app_i18n("dl_reach_sf", initial_lang)),
            class = "btn-sm btn-outline-primary w-100 mt-2",
            icon = shiny::icon("download")
          ),
          shiny::hr(),
          .metric_card(shiny::span(id = "i18n_box_reach_mean", .app_i18n("box_reach_mean", initial_lang)), "reach_stat_mean", "amber"),
          .metric_card(shiny::span(id = "i18n_box_reach_max", .app_i18n("box_reach_max", initial_lang)), "reach_stat_max", "slate")
        ),
        shiny::tags$div(
          class = "walk-analysis-content",
          bslib::card(
          full_screen = TRUE,
          bslib::card_header(shiny::span(id = "i18n_card_reach_header", .app_i18n("card_reach_header", initial_lang))),
          mapgl::maplibreOutput("map_reach", height = "640px")
        ),
        bslib::accordion(
          open = FALSE,
          bslib::accordion_panel(
            title = shiny::span(id = "i18n_reach_doc_title", .app_i18n("reach_doc_title", initial_lang)),
            value = "panel_reach_doc",
            icon = shiny::icon("circle-info"),
            shiny::div(id = "i18n_reach_doc_content", shiny::HTML(.app_i18n("reach_doc_html", initial_lang)))
          )
          )
        )
      )
    ),

    # 2. PESTANA: ISOCRONAS MULTITEMPORALES
    bslib::nav_panel(
      title = shiny::span(id = "i18n_tab_iso", .app_i18n("tab_iso", initial_lang)),
      value = "tab_iso",
      shiny::tags$div(
        class = "walk-analysis-workspace",
        shiny::tags$aside(
          class = "walk-analysis-controls",
          shiny::tags$div(class = "walk-panel-title", shiny::span(id = "i18n_sidebar_iso_title", .app_i18n("sidebar_iso_title", initial_lang))),
          shiny::tags$p(
            id = "i18n_iso_help_click",
            style = "font-size: 0.85rem; color: #495057;",
            .app_i18n("iso_help_click", initial_lang)
          ),
          shiny::textOutput("iso_origin_label"),
          shiny::hr(),
          shiny::selectizeInput(
            inputId = "iso_cutoffs",
            label = .app_i18n("iso_cutoffs_label", initial_lang),
            choices = c("3 min" = 3, "5 min" = 5, "10 min" = 10, "15 min" = 15, "20 min" = 20),
            selected = c(5, 10, 15),
            multiple = TRUE,
            options = list(
              create = TRUE,
              placeholder = "3, 5, 10...",
              plugins = list("remove_button")
            )
          ),
          shiny::textInput(
            inputId = "iso_custom_times_text",
            label = .app_i18n("iso_custom_times_label", initial_lang),
            value = "",
            placeholder = .app_i18n("iso_custom_times_placeholder", initial_lang)
          ),
          shiny::uiOutput("iso_times_preview"),
          shiny::checkboxInput(
            inputId = "iso_rings",
            label = .app_i18n("iso_rings_label", initial_lang),
            value = TRUE
          ),
          shiny::selectInput(
            inputId = "iso_method",
            label = .app_i18n("iso_method_label", initial_lang),
            choices = stats::setNames(
              c("concave", "buffer"),
              c(.app_i18n("iso_method_concave", initial_lang), .app_i18n("iso_method_buffer", initial_lang))
            ),
            selected = "concave"
          ),
          shiny::actionButton(
            inputId = "btn_calc_iso",
            label = shiny::span(id = "i18n_btn_calc_iso", .app_i18n("btn_calc_iso", initial_lang)),
            class = "btn-success w-100",
            icon = shiny::icon("bullseye")
          ),
          shiny::downloadButton(
            outputId = "dl_iso_sf",
            label = shiny::span(id = "i18n_dl_iso_sf", .app_i18n("dl_iso_sf", initial_lang)),
            class = "btn-sm btn-outline-success w-100 mt-2",
            icon = shiny::icon("download")
          )
        ),
        shiny::tags$div(
          class = "walk-analysis-content",
          bslib::card(
          full_screen = TRUE,
          bslib::card_header(shiny::span(id = "i18n_card_iso_header", .app_i18n("card_iso_header", initial_lang))),
          mapgl::maplibreOutput("map_iso", height = "640px")
        ),
        bslib::accordion(
          open = FALSE,
          bslib::accordion_panel(
            title = shiny::span(id = "i18n_accord_iso_table_title", .app_i18n("table_iso_bands_title", initial_lang)),
            value = "panel_iso_table",
            icon = shiny::icon("table"),
            shiny::tableOutput("table_iso_bands")
          ),
          bslib::accordion_panel(
            title = shiny::span(id = "i18n_accord_iso_doc_title", .app_i18n("iso_doc_title", initial_lang)),
            value = "panel_iso_doc",
            icon = shiny::icon("circle-info"),
            shiny::div(id = "i18n_accord_iso_doc_content", shiny::HTML(.app_i18n("iso_doc_html", initial_lang)))
          )
          )
        )
      )
    ),

    # 3. PESTANA: RUTEO Y CIRCUIDAD
    bslib::nav_panel(
      title = shiny::span(id = "i18n_tab_route", .app_i18n("tab_route", initial_lang)),
      value = "tab_route",
      shiny::tags$div(
        class = "walk-analysis-workspace",
        shiny::tags$aside(
          class = "walk-analysis-controls",
          shiny::tags$div(class = "walk-panel-title", shiny::span(id = "i18n_sidebar_route_title", .app_i18n("sidebar_route_title", initial_lang))),
          shiny::radioButtons(
            inputId = "route_mode",
            label = .app_i18n("route_mode_label", initial_lang),
            choices = stats::setNames(
              c("origin", "dest"),
              c(.app_i18n("route_mode_origin", initial_lang), .app_i18n("route_mode_dest", initial_lang))
            ),
            selected = "origin"
          ),
          shiny::actionButton(
            inputId = "btn_random_route",
            label = shiny::span(id = "i18n_btn_random_route", .app_i18n("btn_random_route", initial_lang)),
            class = "btn-secondary w-100 mb-2",
            icon = shiny::icon("shuffle")
          ),
          shiny::actionButton(
            inputId = "btn_calc_route",
            label = shiny::span(id = "i18n_btn_calc_route", .app_i18n("btn_calc_route", initial_lang)),
            class = "btn-primary w-100",
            icon = shiny::icon("route")
          ),
          shiny::downloadButton(
            outputId = "dl_route_sf",
            label = shiny::span(id = "i18n_dl_route_sf", .app_i18n("dl_route_sf", initial_lang)),
            class = "btn-sm btn-outline-primary w-100 mt-2",
            icon = shiny::icon("download")
          ),
          shiny::hr(),
          .metric_card(shiny::span(id = "i18n_box_route_dist", .app_i18n("box_route_dist", initial_lang)), "route_dist", "amber"),
          .metric_card(shiny::span(id = "i18n_box_route_time", .app_i18n("box_route_time", initial_lang)), "route_time", "slate"),
          .metric_card(shiny::span(id = "i18n_box_route_circuity", .app_i18n("box_route_circuity", initial_lang)), "route_circuity", "amber")
        ),
        shiny::tags$div(
          class = "walk-analysis-content",
          bslib::card(
          full_screen = TRUE,
          bslib::card_header(shiny::span(id = "i18n_card_route_header", .app_i18n("card_route_header", initial_lang))),
          mapgl::maplibreOutput("map_route", height = "640px")
        ),
        bslib::accordion(
          open = FALSE,
          bslib::accordion_panel(
            title = shiny::span(id = "i18n_accord_route_doc_title", .app_i18n("route_doc_title", initial_lang)),
            value = "panel_route_doc",
            icon = shiny::icon("circle-info"),
            shiny::div(id = "i18n_accord_route_doc_content", shiny::HTML(.app_i18n("route_doc_html", initial_lang)))
          )
          )
        )
      )
    ),

    # 4. PESTANA: MORFOLOGIA Y CRUCES
    bslib::nav_panel(
      title = shiny::span(id = "i18n_tab_morph", .app_i18n("tab_morph", initial_lang)),
      value = "tab_morph",
      shiny::tags$div(
        class = "walk-analysis-workspace",
        shiny::tags$aside(
          class = "walk-analysis-controls",
          shiny::tags$div(class = "walk-panel-title", shiny::span(id = "i18n_sidebar_morph_title", .app_i18n("sidebar_morph_title", initial_lang))),
          shiny::checkboxGroupInput(
            inputId = "morph_classes",
            label = .app_i18n("morph_classes_label", initial_lang),
            choices = stats::setNames(
              c(1, 3, 4),
              c(
                .app_i18n("morph_class_1", initial_lang),
                .app_i18n("morph_class_3", initial_lang),
                .app_i18n("morph_class_4", initial_lang)
              )
            ),
            selected = c(1, 3, 4)
          ),
          # Leyenda interactiva de morfologia
          shiny::div(
            id = "i18n_morph_legend_box",
            class = "morph-legend-box my-2",
            shiny::HTML(.app_i18n("morph_legend_html", initial_lang))
          ),
          shiny::downloadButton(
            outputId = "dl_morph_sf",
            label = shiny::span(id = "i18n_dl_morph_sf", .app_i18n("dl_morph_sf", initial_lang)),
            class = "btn-sm btn-outline-primary w-100 mt-2",
            icon = shiny::icon("download")
          ),
          shiny::hr(),
          .metric_card(shiny::span(id = "i18n_box_morph_density", .app_i18n("box_morph_density", initial_lang)), "morph_density", "amber"),
          .metric_card(shiny::span(id = "i18n_box_morph_culdesac", .app_i18n("box_morph_culdesac", initial_lang)), "morph_culdesac", "vermilion"),
          .metric_card(shiny::span(id = "i18n_box_morph_ortho", .app_i18n("box_morph_ortho", initial_lang)), "morph_ortho", "spruce")
        ),
        shiny::tags$div(
          class = "walk-analysis-content",
          bslib::card(
          full_screen = TRUE,
          bslib::card_header(shiny::span(id = "i18n_card_morph_header", .app_i18n("card_morph_header", initial_lang))),
          mapgl::maplibreOutput("map_morph", height = "640px")
        ),
        bslib::accordion(
          open = FALSE,
          bslib::accordion_panel(
            title = shiny::span(id = "i18n_accord_morph_doc_title", .app_i18n("morph_doc_title", initial_lang)),
            value = "panel_morph_doc",
            icon = shiny::icon("circle-info"),
            shiny::div(id = "i18n_accord_morph_doc_content", shiny::HTML(.app_i18n("morph_doc_html", initial_lang)))
          )
          )
        )
      )
    ),

    # 5. PESTANA: SIMULACION DE ESCENARIOS E INTERMEDIACION
    bslib::nav_panel(
      title = shiny::span(id = "i18n_tab_scen", .app_i18n("tab_scen", initial_lang)),
      value = "tab_scen",
      shiny::tags$div(
        class = "walk-analysis-workspace",
        shiny::tags$aside(
          class = "walk-analysis-controls",
          shiny::tags$div(class = "walk-panel-title", shiny::span(id = "i18n_sidebar_scen_title", .app_i18n("sidebar_scen_title", initial_lang))),
          shiny::radioButtons(
            inputId = "scen_view_mode",
            label = .app_i18n("scen_view_label", initial_lang),
            choices = stats::setNames(
              c("base_bw", "sim_bw", "delta_bw"),
              c(
                .app_i18n("scen_view_base", initial_lang),
                .app_i18n("scen_view_sim", initial_lang),
                .app_i18n("scen_view_delta", initial_lang)
              )
            ),
            selected = "base_bw"
          ),
          shiny::hr(),
          shiny::sliderInput(
            inputId = "scen_snap_radius",
            label = .app_i18n("scen_snap_label", initial_lang),
            min = 0,
            max = 25,
            value = 0,
            step = 1
          ),
          shiny::tags$p(
            id = "i18n_scen_snap_help",
            class = "text-muted",
            style = "font-size: 0.8rem; margin-top: -6px; margin-bottom: 8px;",
            .app_i18n("scen_snap_help", initial_lang)
          ),
          shiny::selectInput(
            inputId = "scen_analysis_radius",
            label = .app_i18n("scen_radius_label", initial_lang),
            choices = stats::setNames(
              c("0", "400", "800", "1200"),
              c(
                .app_i18n("scen_rad_global", initial_lang),
                .app_i18n("scen_rad_400", initial_lang),
                .app_i18n("scen_rad_800", initial_lang),
                .app_i18n("scen_rad_1200", initial_lang)
              )
            ),
            selected = "0"
          ),
          shiny::actionButton(
            inputId = "btn_recalc_bw_base",
            label = shiny::span(id = "i18n_btn_recalc_bw_base", .app_i18n("btn_recalc_bw_base", initial_lang)),
            class = "btn-sm btn-outline-primary w-100 mb-2",
            icon = shiny::icon("rotate")
          ),
          shiny::hr(),
          shiny::tags$p(
            id = "i18n_scen_edge_instruction",
            style = "font-size: 0.85rem; color: #495057; margin-bottom: 6px; font-weight: 600;",
            .app_i18n("scen_edge_instruction", initial_lang)
          ),
          shiny::selectizeInput(
            inputId = "scen_edge_select",
            label = NULL,
            choices = NULL,
            multiple = TRUE,
            options = list(
              placeholder = .app_i18n("scen_edge_placeholder", initial_lang),
              maxOptions = 100,
              plugins = list("remove_button")
            )
          ),
          shiny::uiOutput("scen_selected_info"),
          shiny::div(
            class = "d-flex gap-2 mb-2",
            shiny::actionButton(
              inputId = "btn_clear_scen",
              label = shiny::span(id = "i18n_btn_clear_scen", .app_i18n("btn_clear_scen", initial_lang)),
              class = "btn-sm btn-outline-danger w-50",
              icon = shiny::icon("trash")
            ),
            shiny::actionButton(
              inputId = "btn_sample_random",
              label = shiny::span(id = "i18n_btn_sample_random", .app_i18n("btn_sample_random", initial_lang)),
              class = "btn-sm btn-outline-secondary w-50",
              icon = shiny::icon("shuffle")
            )
          ),
          shiny::actionButton(
            inputId = "btn_pick_top_bottleneck",
            label = shiny::span(id = "i18n_btn_pick_top_bottleneck", .app_i18n("btn_pick_top_bottleneck", initial_lang)),
            class = "btn-sm btn-outline-danger w-100 mb-2",
            icon = shiny::icon("fire")
          ),
          shiny::sliderInput(
            inputId = "scen_random_n",
            label = .app_i18n("scen_random_n_label", initial_lang),
            min = 1,
            max = 15,
            value = 3,
            step = 1
          ),
          shiny::actionButton(
            inputId = "btn_sim_scenario",
            label = shiny::span(id = "i18n_btn_sim_scenario", .app_i18n("btn_sim_scenario", initial_lang)),
            class = "btn-warning w-100 fw-bold",
            icon = shiny::icon("traffic-light")
          ),
          shiny::downloadButton(
            outputId = "dl_betweenness_base_sf",
            label = shiny::span(id = "i18n_dl_bw_base_sf", .app_i18n("dl_bw_base_sf", initial_lang)),
            class = "btn-sm btn-outline-primary w-100 mt-2",
            icon = shiny::icon("download")
          ),
          shiny::downloadButton(
            outputId = "dl_betweenness_sim_sf",
            label = shiny::span(id = "i18n_dl_bw_sim_sf", .app_i18n("dl_bw_sim_sf", initial_lang)),
            class = "btn-sm btn-outline-success w-100 mt-1",
            icon = shiny::icon("download")
          ),
          shiny::downloadButton(
            outputId = "dl_scen_sf",
            label = shiny::span(id = "i18n_dl_scen_sf", .app_i18n("dl_scen_sf", initial_lang)),
            class = "btn-sm btn-outline-secondary w-100 mt-1",
            icon = shiny::icon("download")
          )
        ),
        shiny::tags$div(
          class = "walk-analysis-content",
          bslib::card(
          full_screen = TRUE,
          bslib::card_header(shiny::span(id = "i18n_card_scen_header", .app_i18n("card_scen_header", initial_lang))),
          mapgl::maplibreOutput("map_scenarios", height = "640px")
        ),
        shiny::tags$div(
          class = "walk-scenario-metrics",
          .metric_card(shiny::span(id = "i18n_box_scen_bottleneck", .app_i18n("box_scen_bottleneck", initial_lang)), "scen_top_base_stat", "amber"),
          .metric_card(shiny::span(id = "i18n_box_scen_diverted", .app_i18n("box_scen_diverted", initial_lang)), "scen_top_sim_stat", "vermilion"),
          .metric_card(shiny::span(id = "i18n_box_scen_closed_len", .app_i18n("box_scen_closed_len", initial_lang)), "scen_closed_len", "slate"),
          .metric_card(shiny::span(id = "i18n_box_scen_mean_bw", .app_i18n("box_scen_mean_bw", initial_lang)), "scen_delta_bw_stat", "amber")
        ),
        bslib::accordion(
          open = FALSE,
          bslib::accordion_panel(
            title = shiny::span(id = "i18n_accord_scen_table_top_title", .app_i18n("table_diverted_title", initial_lang)),
            value = "panel_scen_table_top",
            icon = shiny::icon("arrow-trend-up"),
            shiny::tableOutput("table_top_diverted")
          ),
          bslib::accordion_panel(
            title = shiny::span(id = "i18n_accord_scen_table_closed_title", .app_i18n("table_closed_title", initial_lang)),
            value = "panel_scen_table_closed",
            icon = shiny::icon("table-list"),
            shiny::tableOutput("table_closed_edges")
          ),
          bslib::accordion_panel(
            title = shiny::span(id = "i18n_accord_scen_doc_title", .app_i18n("scen_doc_title", initial_lang)),
            value = "panel_scen_doc",
            icon = shiny::icon("circle-info"),
            shiny::div(id = "i18n_accord_scen_doc_content", shiny::HTML(.app_i18n("scen_doc_html", initial_lang)))
          )
          )
        )
      )
    ),

    # 6. PESTANA: GUIA Y GENERADOR DE CODIGO R
    bslib::nav_panel(
      title = shiny::span(id = "i18n_tab_code", .app_i18n("tab_code", initial_lang)),
      value = "tab_code",
      bslib::card(
        bslib::card_header(
          shiny::div(
            class = "d-flex justify-content-between align-items-center w-100",
            shiny::div(
              shiny::span(id = "i18n_tab_code_title", shiny::tags$strong(.app_i18n("tab_code_header", initial_lang))),
              shiny::span(id = "i18n_tab_code_sync", paste0(" ", .app_i18n("tab_code_sync", initial_lang)))
            ),
            shiny::div(
              class = "d-flex gap-2",
              shiny::actionButton(
                inputId = "btn_copy_code",
                label = shiny::span(id = "i18n_btn_copy_code", .app_i18n("btn_copy_code", initial_lang)),
                icon = shiny::icon("copy"),
                class = "btn-sm btn-outline-primary",
                onclick = "copyCodeToClipboard()"
              ),
              shiny::downloadButton(
                outputId = "dl_code_script",
                label = shiny::span(id = "i18n_dl_code_script", .app_i18n("dl_code_script", initial_lang)),
                class = "btn-sm btn-outline-secondary",
                icon = shiny::icon("file-arrow-down")
              )
            )
          )
        ),
        shiny::div(
          class = "row mb-3",
          shiny::div(
            class = "col-md-5",
            shiny::selectInput(
              inputId = "code_module_filter",
              label = .app_i18n("code_filter_label", initial_lang),
              choices = stats::setNames(
                c("all", "network", "reach", "iso", "route", "morph", "scen"),
                c(
                  .app_i18n("code_filt_all", initial_lang),
                  .app_i18n("code_filt_net", initial_lang),
                  .app_i18n("code_filt_reach", initial_lang),
                  .app_i18n("code_filt_iso", initial_lang),
                  .app_i18n("code_filt_route", initial_lang),
                  .app_i18n("code_filt_morph", initial_lang),
                  .app_i18n("code_filt_scen", initial_lang)
                )
              ),
              selected = "all"
            )
          ),
          shiny::div(
            class = "col-md-7 d-flex align-items-center",
            shiny::tags$p(
              id = "i18n_code_info_text",
              class = "text-muted mb-0",
              style = "font-size: 0.85rem;",
              .app_i18n("code_info_text", initial_lang)
            )
          )
        ),
        shiny::div(
          class = "tex2jax_ignore no-math",
          shiny::verbatimTextOutput("code_text_display")
        )
      )
    ),

    # Nav Spacer & Selector de Idioma
    bslib::nav_spacer(),
    bslib::nav_item(
      shiny::div(
        style = "display: flex; align-items: center; gap: 6px; padding: 0 4px;",
        shiny::actionButton(
          inputId = "btn_stop_app",
          label = shiny::tags$span(class = "visually-hidden", id = "i18n_btn_stop_app", .app_i18n("btn_stop_app", initial_lang)),
          class = "btn-sm btn-outline-danger walk-stop-button",
          icon = shiny::icon("power-off"),
          title = .app_i18n("btn_stop_app", initial_lang)
        ),
        shiny::tags$div(
          style = "min-width: 110px;",
          shiny::selectInput(
            inputId = "app_lang",
            label = NULL,
            choices = c("Espa\u00f1ol" = "es", "English" = "en"),
            selected = initial_lang,
            width = "110px"
          )
        )
      )
    )
  )
}

# Spatial Loader for Custom Uploads (GeoPackage, Zipped Shapefile, GeoJSON, Multi-file Shapefile)
