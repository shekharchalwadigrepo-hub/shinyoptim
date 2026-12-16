# shinyoptim 0.1.0

## New features

* Initial CRAN release.
* `audit_shiny_app()` performs static analysis for common performance anti-patterns.
* `suggest_optimizations()` and `optimization_report()` provide prioritized recommendations.
* Helpers: `cached_reactive()`, `debounced_input()`, `efficient_data_load()`,
  `extended_task_wrapper()`, `event_bound()`, `memory_tips()`, `data_module_template()`,
  `shinyproxy_snippet()`, and `create_sample_slow_app()`.
* Includes a sample slow app under `inst/examples/slow_app/`.
* Easy scaling helpers: `scaling_tips()`, `print_scaling_tips()`, and `shinyproxy_scaling_snippet()`.
* Vignette includes a complete end-to-end example.

## Bug fixes

* Fixed CRAN incoming check notes:
  - Rephrased DESCRIPTION to avoid "debouncing" spelling flag.
  - Removed `qs` from Suggests (not in mainstream repositories).
  - Updated CITATION file to modern `bibentry()` style.
