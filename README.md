# shinyoptim

Higher-level tools for **optimizing and scaling R Shiny applications**.

## Why this package?

The Shiny ecosystem has excellent specialized tools:

| Concern              | Existing tools                          |
|----------------------|-----------------------------------------|
| Profiling            | `profvis`, `reactlog`                   |
| Load testing         | `shinyloadtest` + shinycannon           |
| Caching              | `shiny::bindCache`, `cachem`            |
| Async / non-blocking | `promises`, `future`, ExtendedTask, `shiny.worker` |
| Version benchmarking | `shiny.benchmark`                       |
| Metrics              | `openmetrics`, Shiny OpenTelemetry      |

What’s missing is a **practical, higher-level package** that:

- Audits apps for common performance anti-patterns
- Surfaces prioritized, actionable recommendations
- Provides convenient helpers for the highest-impact techniques

`shinyoptim` fills that gap.

## Installation

```r
# From CRAN (once released)
install.packages("shinyoptim")

# Development version
remotes::install_github("shekharchalwadigrepo-hub/shinyoptim")
```

## CRAN readiness

This package is prepared for CRAN submission. Before submitting:

1. Confirm the package name is available: `available::available("shinyoptim")`.
2. Run `devtools::document()`, `devtools::check()`, and multi-platform checks (rhub / win-builder).
3. Update `cran-comments.md` with actual check results.
4. Submit via `devtools::submit_cran()`.

**Author:** Shekhar Eranna Chalwadi  
**GitHub:** [shekharchalwadigrepo-hub](https://github.com/shekharchalwadigrepo-hub)

## Quick start

```r
library(shinyoptim)

# 1. Audit an existing app
findings <- audit_shiny_app("path/to/my-shiny-app")
print(findings)

# 2. Get a full report
optimization_report("path/to/my-shiny-app")

# 3. Use helpers inside your app
server <- function(input, output, session) {
  # Debounce a chatty input
  debounced_search <- debounced_input(reactive(input$search), 400)

  # Cached reactive
  filtered <- cached_reactive({
    big_data |> dplyr::filter(category == input$category)
  }, input$category)

  # Efficient loading suggestion
  print(efficient_data_load("data/big.feather", "arrow"))
}
```

## Main functions

- `audit_shiny_app()` — static scan for common issues (now with more rules: req(), <<- , renderUI, modules, data copies, ...)
- `suggest_optimizations()` — prioritized recommendations
- `optimization_report()` — combined audit + suggestions
- `cached_reactive()` — easy `bindCache` wrapper
- `debounced_input()` — convenient debounce
- `efficient_data_load()` — returns efficient loading expressions
- `event_bound()` — convenient `bindEvent` wrapper
- `shinyproxy_snippet()` — basic ShinyProxy YAML snippet
- `scaling_tips()` / `print_scaling_tips()` — recommendations by expected concurrent users
- `shinyproxy_scaling_snippet()` — ShinyProxy config with resource limits

## Easy scaling

```r
# Get advice for your expected load
print_scaling_tips(50)

# Starting config
cat(shinyproxy_scaling_snippet("myapp", "myorg/myapp:latest", memory = "2G"))
```

The package helps you both **optimize** the app and **scale** it with clear, practical guidance.

## Sample slow app

```r
create_sample_slow_app("slow_app")
optimization_report("slow_app")
```

Or use the included example:
```r
system.file("examples/slow_app", package = "shinyoptim")
```

## pkgdown site

```r
# After documenting
pkgdown::build_site()
```

See `_pkgdown.yml` for the configuration.

## Roadmap

- Deeper static analysis / lintr-style rules
- Runtime instrumentation hooks
- More advanced module templates
- Helpers for ShinyProxy / multi-process deployment
- Integration with OpenTelemetry / metrics

## Development

```r
devtools::document()
devtools::load_all()
devtools::test()
devtools::check()
```

## License

MIT
