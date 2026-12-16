#' Audit a Shiny app for common performance issues
#'
#' Performs a lightweight static analysis of Shiny app source files looking
#' for frequent performance anti-patterns.
#'
#' @param path Path to the app directory (containing `app.R` or `server.R` / `ui.R`).
#' @param recursive Logical; whether to search subdirectories.
#' @return A data.frame of findings with columns: `issue`, `severity`, `file`, `suggestion`.
#' @export
#' @examples
#' \dontrun{
#' # Audit the current directory
#' findings <- audit_shiny_app(".")
#' print(findings)
#'
#' # Audit a specific app and only top-level files
#' findings <- audit_shiny_app("path/to/myapp", recursive = FALSE)
#'
#' # Use the included sample slow app
#' app_path <- system.file("examples/slow_app", package = "shinyoptim")
#' optimization_report(app_path)
#' }
audit_shiny_app <- function(path = ".", recursive = TRUE) {
  if (!dir.exists(path)) {
    cli::cli_abort("Directory {.path {path}} does not exist.")
  }

  cli::cli_alert_info("Auditing Shiny app at {.path {path}}")

  files <- list.files(
    path,
    pattern = "\\.[Rr]$",
    full.names = TRUE,
    recursive = recursive
  )

  if (length(files) == 0) {
    cli::cli_alert_warning("No R files found.")
    return(empty_findings())
  }

  findings <- empty_findings()

  patterns <- list(
    list(
      regex = "(read\\.csv|read\\.table|readr::read_|data\\.table::fread|vroom::vroom|readRDS)",
      context = "reactive\\(|render[A-Z]",
      issue = "Possible data loading inside reactive or render function",
      severity = "high",
      suggestion = "Move data loading to global scope, a module initializer, or use efficient formats (arrow, qs) + caching. Load once, not per session/reactive."
    ),
    list(
      regex = "renderPlot\\(|renderPlotly\\(|renderHighchart",
      context = "bindCache",
      invert_context = TRUE,
      issue = "Heavy render function without obvious bindCache",
      severity = "medium",
      suggestion = "Consider wrapping with shiny::bindCache() if the output is expensive and keys can be determined."
    ),
    list(
      regex = "sliderInput|textInput|selectInput",
      context = "debounce|throttle",
      invert_context = TRUE,
      issue = "Input that may benefit from debounce/throttle",
      severity = "low",
      suggestion = "Use shiny::debounce() or throttle() on chatty inputs that trigger expensive reactives."
    ),
    list(
      regex = "Sys\\.sleep|for\\s*\\(|while\\s*\\(",
      context = "future|promises|ExtendedTask|mirai",
      invert_context = TRUE,
      issue = "Potential blocking code (loops or sleep) without async",
      severity = "medium",
      suggestion = "Consider offloading long work with promises + future, ExtendedTask, or shiny.worker."
    ),
    list(
      regex = "input\\$",
      context = "req\\(",
      invert_context = TRUE,
      issue = "Inputs used without req() guard",
      severity = "medium",
      suggestion = "Wrap reactive expressions and outputs with req(input$xxx) to avoid unnecessary computation when inputs are not ready."
    ),
    list(
      regex = "<<-|assign\\(",
      context = NULL,
      issue = "Possible use of <<- or assign() (can cause memory issues)",
      severity = "medium",
      suggestion = "Avoid <<- for shared state; prefer reactiveValues, modules, or explicit function returns. Large objects with <<- can prevent garbage collection."
    ),
    list(
      regex = "renderUI\\(",
      context = "update[A-Z]",
      invert_context = TRUE,
      issue = "renderUI used where update*Input might be more efficient",
      severity = "low",
      suggestion = "Prefer updateSelectInput / updateSliderInput etc. over recreating UI with renderUI when only values change."
    ),
    list(
      regex = "data\\.frame|as\\.data\\.frame|tibble",
      context = "copy|duplicate",
      invert_context = TRUE,
      issue = "Possible unnecessary data copies (data.frame / tibble conversions)",
      severity = "low",
      suggestion = "Prefer data.table or arrow for large data; avoid repeated as.data.frame() which can copy large objects."
    ),
    list(
      regex = "moduleServer|callModule",
      context = NULL,
      invert_context = TRUE,
      issue = "Large app without modules (possible maintainability / memory issue)",
      severity = "low",
      suggestion = "Break large apps into modules to improve organization and potentially reduce memory usage per session."
    ),
    list(
      regex = "renderTable\\(",
      context = "DT::|reactable::",
      invert_context = TRUE,
      issue = "Using renderTable for potentially large data",
      severity = "medium",
      suggestion = "Prefer DT::renderDT() or reactable with server-side processing for large tables."
    ),
    list(
      regex = "ggplot\\(|plotly::plot_ly",
      context = "bindCache|renderCachedPlot",
      invert_context = TRUE,
      issue = "Complex plot without caching",
      severity = "medium",
      suggestion = "Cache expensive plots with bindCache() or renderCachedPlot()."
    ),
    list(
      regex = "observe\\(|observeEvent\\(",
      context = "bindEvent",
      invert_context = TRUE,
      issue = "Possible expensive work in observe without bindEvent",
      severity = "low",
      suggestion = "Use bindEvent() to control when expensive observers re-execute."
    )
  )

  for (f in files) {
    content <- paste(readLines(f, warn = FALSE), collapse = "\n")
    for (p in patterns) {
      if (grepl(p$regex, content, ignore.case = TRUE)) {
        has_context <- if (!is.null(p$context)) grepl(p$context, content, ignore.case = TRUE) else TRUE
        if (isTRUE(p$invert_context)) has_context <- !has_context
        if (has_context || is.null(p$context)) {
          findings <- rbind(findings, data.frame(
            issue = p$issue,
            severity = p$severity,
            file = basename(f),
            suggestion = p$suggestion,
            stringsAsFactors = FALSE
          ))
        }
      }
    }
  }

  # Deduplicate roughly
  findings <- unique(findings)

  if (nrow(findings) == 0) {
    cli::cli_alert_success("No obvious anti-patterns detected (static scan is limited).")
  } else {
    cli::cli_alert_warning("Found {nrow(findings)} potential issue(s).")
  }

  findings
}

empty_findings <- function() {
  data.frame(
    issue = character(),
    severity = character(),
    file = character(),
    suggestion = character(),
    stringsAsFactors = FALSE
  )
}

#' Generate prioritized optimization suggestions
#'
#' @param audit_results Optional data.frame from `audit_shiny_app()`.
#' @return A character vector of recommendations, ordered by typical impact.
#' @export
#' @examples
#' # Basic suggestions
#' suggest_optimizations()
#'
#' \dontrun{
#' # Suggestions informed by an audit
#' findings <- audit_shiny_app("myapp")
#' suggest_optimizations(findings)
#' }
suggest_optimizations <- function(audit_results = NULL) {
  base <- c(
    "1. Profile first with profvis::profvis() -- measure, don't guess the bottleneck.",
    "2. Use shiny::bindCache() on expensive reactives and render* functions (especially plots).",
    "3. Apply shiny::debounce() or throttle() to chatty inputs (sliders, free-text search).",
    "4. Guard computations with req() so they only run when inputs are ready.",
    "5. Prefer efficient data formats: arrow::read_feather/parquet, qs::qread, data.table::fread, or vroom.",
    "6. Load data once (global or module init), not inside reactives.",
    "7. Offload long-running work with promises + future, or Shiny's ExtendedTask (1.8.1+).",
    "8. For large tables use server-side processing (DT::renderDT, reactable).",
    "9. Test concurrency with shinyloadtest before production scaling.",
    "10. For multi-user production: multi-process setups (Shiny Server Pro, ShinyProxy, Posit Connect)."
  )

  if (!is.null(audit_results) && is.data.frame(audit_results) && nrow(audit_results) > 0) {
    high <- audit_results[audit_results$severity == "high", ]
    if (nrow(high) > 0) {
      base <- c(
        "HIGH PRIORITY from audit:",
        unique(high$suggestion),
        "",
        base
      )
    }
  }

  base
}

#' Convenience wrapper for a cached reactive
#'
#' @param expr Expression to evaluate (unquoted).
#' @param ... Cache key expressions (unquoted), passed to `shiny::bindCache()`.
#' @param cache Cache object or string ("app", "session"); passed to `bindCache`.
#' @return A reactive expression with caching applied.
#' @export
#' @examples
#' \dontrun{
#' # Inside a Shiny server function
#' filtered <- cached_reactive({
#'   req(input$category)
#'   big_data[big_data$category == input$category, ]
#' }, input$category)
#'
#' # With a custom cache
#' filtered <- cached_reactive({
#'   expensive_compute(input$x)
#' }, input$x, cache = "session")
#' }
cached_reactive <- function(expr, ..., cache = "app") {
  shiny::reactive(rlang::enexpr(expr)) |>
    shiny::bindCache(..., cache = cache)
}

#' Suggest or return an efficient data-loading expression
#'
#' @param path Character string. Path to the data file.
#' @param format Character. Preferred format. One of "arrow", "qs", "data.table", "vroom", "rds".
#' @return A language object (call) that can be printed or evaluated.
#' @export
#' @examples
#' # Different formats
#' efficient_data_load("data/sales.feather", "arrow")
#' efficient_data_load("data/sales.qs", "qs")
#' efficient_data_load("data/sales.csv", "data.table")
#' efficient_data_load("data/sales.csv", "vroom")
#' efficient_data_load("data/sales.rds", "rds")
#'
#' \dontrun{
#' # Evaluate the expression
#' data <- eval(efficient_data_load("data/sales.feather", "arrow"))
#' }
efficient_data_load <- function(path, format = c("arrow", "qs", "data.table", "vroom", "rds")) {
  if (!is.character(path) || length(path) != 1) {
    cli::cli_abort("{.arg path} must be a single character string.")
  }
  format <- match.arg(format)

  expr <- switch(format,
    arrow      = rlang::expr(arrow::read_feather(!!path)),
    qs         = rlang::expr(qs::qread(!!path)),
    data.table = rlang::expr(data.table::fread(!!path)),
    vroom      = rlang::expr(vroom::vroom(!!path)),
    rds        = rlang::expr(readRDS(!!path))
  )
  expr
}

#' Helper to wrap an input with debounce
#'
#' @param input_reactive A reactive expression (typically `reactive(input$something)`).
#' @param millis Numeric. Debounce delay in milliseconds. Must be positive.
#' @return A debounced reactive.
#' @export
#' @examples
#' \dontrun{
#' # Debounce a text input
#' search <- debounced_input(reactive(input$search), millis = 400)
#'
#' # Debounce a slider
#' bins <- debounced_input(reactive(input$bins), millis = 250)
#'
#' # Use in a reactive
#' filtered <- reactive({
#'   req(search())
#'   data[grepl(search(), data$name), ]
#' })
#' }
debounced_input <- function(input_reactive, millis = 300) {
  if (!is.numeric(millis) || length(millis) != 1 || millis <= 0) {
    cli::cli_abort("{.arg millis} must be a single positive number.")
  }
  shiny::debounce(input_reactive, millis)
}

#' Generate a simple optimization report (text)
#'
#' @param path Path to the Shiny app.
#' @return Invisibly returns the findings; prints a summary report.
#' @export
#' @examples
#' \dontrun{
#' # Full report on current directory
#' optimization_report(".")
#'
#' # Report on the sample app
#' app_path <- system.file("examples/slow_app", package = "shinyoptim")
#' optimization_report(app_path)
#'
#' # Or create a temporary sample
#' tmp <- tempfile()
#' create_sample_slow_app(tmp)
#' optimization_report(tmp)
#' }
optimization_report <- function(path = ".") {
  findings <- audit_shiny_app(path)
  suggestions <- suggest_optimizations(findings)

  cli::cli_h1("shinyoptim Optimization Report")
  cli::cli_h2("Audit Findings")
  if (nrow(findings) == 0) {
    cli::cli_alert_success("No major issues detected by static scan.")
  } else {
    print(findings)
  }
  cli::cli_h2("Recommendations")
  for (s in suggestions) cli::cli_li(s)

  invisible(findings)
}

#' Memory optimization tips
#'
#' Returns a character vector of practical memory-related tips for Shiny apps.
#'
#' @return Character vector of tips.
#' @export
#' @examples
#' tips <- memory_tips()
#' print(tips)
#' print_memory_tips()
memory_tips <- function() {
  c(
    "Load data once in global scope or a shared module, not per session.",
    "Prefer arrow / qs / data.table over base data.frame for large datasets.",
    "Avoid <<- and large objects in the global environment that prevent GC.",
    "Use bindCache with disk or Redis backend for large intermediate results.",
    "Call gc() sparingly after large operations if memory pressure is observed.",
    "Monitor with pryr::mem_used() or profmem during development.",
    "For multi-process deployments, ensure each process has enough RAM; consider maxProc limits."
  )
}

#' Convenience wrapper for ExtendedTask (Shiny >= 1.8.1)
#'
#' Creates an ExtendedTask that runs a function asynchronously.
#'
#' @param fn Function to run (should accept the arguments you will pass to invoke).
#' @param ... Additional arguments passed to shiny::ExtendedTask (e.g. priority).
#' @return An ExtendedTask object.
#' @export
#' @examples
#' \dontrun{
#' # Create an ExtendedTask (requires Shiny >= 1.8.1)
#' task <- extended_task_wrapper(function(n) {
#'   Sys.sleep(1)
#'   rnorm(n)
#' })
#'
#' # In server:
#' # observeEvent(input$go, task$invoke(input$n))
#' # output$result <- renderPrint(task$result())
#' }
extended_task_wrapper <- function(fn, ...) {
  if (!exists("ExtendedTask", where = asNamespace("shiny"), inherits = FALSE)) {
    cli::cli_abort("ExtendedTask requires Shiny >= 1.8.1")
  }
  shiny::ExtendedTask$new(fn, ...)
}

#' Generate a simple Shiny module template for efficient data handling
#'
#' Returns a character string containing a starter module that loads data once
#' and provides a filtered reactive with optional caching.
#'
#' @param module_id Default module ID.
#' @return Character string with the module code (can be cat()ed or written to file).
#' @export
#' @examples
#' # Print a template
#' cat(data_module_template("sales"))
#'
#' # Custom module id
#' cat(data_module_template("inventory"))
data_module_template <- function(module_id = "data") {
  paste0('
# Efficient data module (paste into your app or a separate file)
', module_id, 'UI <- function(id) {
  ns <- shiny::NS(id)
  shiny::tagList(
    # Add your inputs here, e.g.
    # shiny::selectInput(ns("filter"), "Filter", choices = NULL)
  )
}

', module_id, 'Server <- function(id, data_path = NULL) {
  shiny::moduleServer(id, function(input, output, session) {
    # Load data once when the module starts (or from global)
    data <- shiny::reactiveVal(NULL)
    shiny::observe({
      if (!is.null(data_path) && file.exists(data_path)) {
        data(eval(shinyoptim::efficient_data_load(data_path, "arrow")))
      }
    })

    # Example filtered reactive with caching
    filtered <- shinyoptim::cached_reactive({
      req(data())
      # data() |> dplyr::filter(...)
      data()
    }, input$filter)  # adjust keys

    list(
      data = data,
      filtered = filtered
    )
  })
}
')
}

#' Print memory tips
#'
#' @export
print_memory_tips <- function() {
  tips <- memory_tips()
  cli::cli_h2("Memory Optimization Tips")
  for (t in tips) cli::cli_li(t)
  invisible(tips)
}

#' Convenience wrapper for bindEvent
#'
#' @param x A reactive, observer, or render function.
#' @param ... Event expressions.
#' @return Object with bindEvent applied.
#' @export
event_bound <- function(x, ...) {
  shiny::bindEvent(x, ...)
}

#' Generate a basic ShinyProxy application.yml snippet
#'
#' @param app_name Name of the app.
#' @param image Docker image name.
#' @return Character string with YAML snippet.
#' @export
#' @examples
#' cat(shinyproxy_snippet("myapp", "myorg/myapp:latest"))
#' cat(shinyproxy_snippet("dashboard", "registry.example.com/dashboard:1.2"))
shinyproxy_snippet <- function(app_name = "myapp", image = "myorg/myapp:latest") {
  paste0("
- id: ", app_name, "
  display-name: ", app_name, "
  description: Optimized Shiny app
  container-image: ", image, "
  container-cmd: [\"R\", \"-e\", \"shiny::runApp('/app')\"]
  container-memory: 1G
  container-cpu: 1
")
}

#' Create a deliberately slow sample Shiny app for testing / vignette
#'
#' Writes a minimal slow app to the given directory.
#'
#' @param path Directory to create the app in (will be created if needed).
#' @return Path to the created app (invisibly).
#' @export
#' @examples
#' \dontrun{
#' # Create in a temporary directory
#' tmp <- tempfile()
#' create_sample_slow_app(tmp)
#' list.files(tmp)
#'
#' # Audit it immediately
#' audit_shiny_app(tmp)
#' }
create_sample_slow_app <- function(path = "slow_app") {
  dir.create(path, showWarnings = FALSE, recursive = TRUE)
  app_code <- '
library(shiny)

ui <- fluidPage(
  titlePanel("Slow Sample App"),
  sidebarLayout(
    sidebarPanel(
      sliderInput("bins", "Number of bins:", min = 1, max = 50, value = 30),
      textInput("filter", "Filter (unused but chatty):"),
      actionButton("go", "Compute")
    ),
    mainPanel(
      plotOutput("distPlot"),
      tableOutput("table")
    )
  )
)

server <- function(input, output, session) {
  # Bad: data loading inside reactive
  data <- reactive({
    Sys.sleep(0.5)  # simulate slow load
    faithful
  })

  output$distPlot <- renderPlot({
    x <- data()[, 2]
    bins <- seq(min(x), max(x), length.out = input$bins + 1)
    hist(x, breaks = bins, col = "darkgray", border = "white")
  })

  output$table <- renderTable({
    head(data(), 10)
  })
}

shinyApp(ui, server)
'
  writeLines(app_code, file.path(path, "app.R"))
  cli::cli_alert_success("Sample slow app created at {.path {path}}")
  invisible(path)
}

#' Scaling strategy suggestions
#'
#' Returns practical recommendations for scaling a Shiny app based on
#' typical concurrent-user targets.
#'
#' @param target_users Approximate number of concurrent users you expect.
#' @return Character vector of scaling recommendations.
#' @export
#' @examples
#' scaling_tips(10)
#' scaling_tips(50)
#' scaling_tips(200)
scaling_tips <- function(target_users = 20) {
  if (!is.numeric(target_users) || target_users < 1) {
    cli::cli_abort("{.arg target_users} must be a positive number.")
  }

  tips <- c(
    "Start by optimizing the single-process app (audit + cache + async) before adding infrastructure."
  )

  if (target_users <= 5) {
    tips <- c(tips,
      "A single R process is often enough.",
      "Use bindCache and debounce; test with a few manual sessions."
    )
  } else if (target_users <= 30) {
    tips <- c(tips,
      "Consider Shiny Server Open Source with careful tuning, or ShinyProxy.",
      "Enable multi-process if using Shiny Server Pro / Posit Connect.",
      "Use shinyloadtest to measure capacity.",
      "Share caches across processes with cachem disk or Redis."
    )
  } else {
    tips <- c(tips,
      "Use ShinyProxy, Shiny Server Pro, or Posit Connect with multiple processes/containers.",
      "Horizontal scaling: multiple containers behind a load balancer.",
      "Externalize heavy work (promises/future, ExtendedTask, or a separate worker service).",
      "Use a shared cache (Redis) so processes benefit from each other's work.",
      "Monitor with OpenTelemetry or openmetrics.",
      "Load-test thoroughly with shinyloadtest + shinycannon."
    )
  }

  tips <- c(tips,
    "Always profile (profvis) and load-test before and after scaling changes.",
    "See shinyproxy_snippet() for a starting Docker/ShinyProxy config."
  )
  tips
}

#' Print scaling tips
#'
#' @param target_users Approximate concurrent users.
#' @export
#' @examples
#' print_scaling_tips(20)
print_scaling_tips <- function(target_users = 20) {
  tips <- scaling_tips(target_users)
  cli::cli_h2("Scaling Tips (target ~{target_users} concurrent users)")
  for (t in tips) cli::cli_li(t)
  invisible(tips)
}

#' Generate a more complete ShinyProxy application.yml snippet with scaling options
#'
#' @param app_name App id.
#' @param image Docker image.
#' @param memory Memory limit (e.g. "1G", "2G").
#' @param cpu CPU limit.
#' @param max_instances Maximum number of containers (for auto-scaling setups).
#' @return Character string with YAML.
#' @export
#' @examples
#' cat(shinyproxy_scaling_snippet("myapp", "myorg/myapp:latest", memory = "2G", max_instances = 5))
shinyproxy_scaling_snippet <- function(app_name = "myapp",
                                       image = "myorg/myapp:latest",
                                       memory = "1G",
                                       cpu = 1,
                                       max_instances = 3) {
  paste0("
- id: ", app_name, "
  display-name: ", app_name, "
  description: Optimized and scalable Shiny app
  container-image: ", image, "
  container-cmd: [\"R\", \"-e\", \"shiny::runApp('/app', host = '0.0.0.0', port = 3838)\"]
  container-memory: ", memory, "
  container-cpu: ", cpu, "
  # For environments that support it, limit concurrent instances
  # max-instances: ", max_instances, "
")
}

#' Run full optimization suggestions workflow
#'
#' Audits a Shiny app and returns prioritized, actionable suggestions.
#' This is the main convenience function for "what should I fix?".
#'
#' @param path Path to the Shiny app directory.
#' @param recursive Logical; search subdirectories.
#' @param print Logical; whether to print a formatted report.
#' @return A list with components `findings` (data.frame) and `suggestions` (character).
#' @export
#' @examples
#' \dontrun{
#' # Full suggestions for current directory
#' result <- get_optimization_suggestions(".")
#'
#' # On the sample slow app
#' app_path <- system.file("examples/slow_app", package = "shinyoptim")
#' get_optimization_suggestions(app_path)
#'
#' # Quiet version
#' result <- get_optimization_suggestions(app_path, print = FALSE)
#' result$suggestions
#' }
get_optimization_suggestions <- function(path = ".", recursive = TRUE, print = TRUE) {
  findings <- audit_shiny_app(path, recursive = recursive)
  suggestions <- suggest_optimizations(findings)

  result <- list(
    findings = findings,
    suggestions = suggestions
  )

  if (isTRUE(print)) {
    cli::cli_h1("shinyoptim Optimization Suggestions")
    cli::cli_h2("Findings")
    if (nrow(findings) == 0) {
      cli::cli_alert_success("No major issues detected by static scan.")
    } else {
      print(findings)
    }
    cli::cli_h2("Prioritized Suggestions")
    for (s in suggestions) {
      if (nzchar(trimws(s))) cli::cli_li(s)
    }
  }

  invisible(result)
}


