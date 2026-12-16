## Test environments
* local R 4.4.1 (2024-06-14 ucrt) on Windows 11 x64 (build 26300)
* Platform: x86_64-w64-mingw32

## R CMD check results
0 errors | 0 warnings | 2 notes

## Notes explained
* Packages suggested but not available for checking: 'shinyloadtest', 'arrow', 'qs'
  These are in Suggests only and are not required for the package to function.
* unable to verify current time
  Common Windows note about file timestamps; does not affect package functionality.

## Comments
* This is the first submission of shinyoptim.
* Package name availability confirmed via available::available().
* All examples that interact with the filesystem or start Shiny apps are wrapped in \dontrun{}.
* Vignette builds cleanly.
* No reverse dependencies.
