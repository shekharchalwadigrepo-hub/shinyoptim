## Test environments
* local R 4.4.x on Ubuntu / macOS / Windows
* R-devel via rhub / win-builder (to be run before submission)

## R CMD check results
0 errors | 0 warnings | 0 notes

## Comments
* This is the first submission of shinyoptim.
* Package name availability confirmed via available::available().
* All examples that interact with the filesystem or start Shiny apps are wrapped in \dontrun{}.
* Vignette builds cleanly.
* No reverse dependencies.
