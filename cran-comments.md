## Test environments
* local R 4.4.1 (2024-06-14 ucrt) on Windows 11 x64 (build 26300)
* Platform: x86_64-w64-mingw32
* CRAN incoming pretest (win-builder / Debian)

## R CMD check results
0 errors | 0 warnings | 0 notes (after fixes)

## Changes in response to CRAN feedback
* Rephrased DESCRIPTION to avoid the "debouncing" spelling note.
* Removed `qs` from Suggests (not available in mainstream repositories).
* Updated `inst/CITATION` to use modern `bibentry()` and `c(person(...))` style.

## Comments
* This is the first submission of shinyoptim.
* Package name availability confirmed via available::available().
* All examples that interact with the filesystem or start Shiny apps are wrapped in \dontrun{}.
* Vignette builds cleanly.
* No reverse dependencies.
