test_that("audit_shiny_app validates path", {
  expect_error(audit_shiny_app("/nonexistent/path/xyz123"), "does not exist")
  expect_s3_class(audit_shiny_app(tempdir()), "data.frame")
  expect_equal(ncol(audit_shiny_app(tempdir())), 4)
})

test_that("suggest_optimizations returns character vector", {
  res <- suggest_optimizations()
  expect_type(res, "character")
  expect_gt(length(res), 5)

  fake <- data.frame(
    issue = "test",
    severity = "high",
    file = "app.R",
    suggestion = "Do better",
    stringsAsFactors = FALSE
  )
  res2 <- suggest_optimizations(fake)
  expect_true(any(grepl("HIGH PRIORITY", res2)))
})

test_that("efficient_data_load returns language", {
  expr <- efficient_data_load("test.csv", "arrow")
  expect_true(is.language(expr) || is.call(expr))
  expect_error(efficient_data_load("x", "badformat"))
})

test_that("memory_tips returns tips", {
  tips <- memory_tips()
  expect_type(tips, "character")
  expect_gt(length(tips), 3)
})

test_that("create_sample_slow_app works", {
  tmp <- tempfile()
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
  path <- create_sample_slow_app(tmp)
  expect_true(file.exists(file.path(path, "app.R")))
  content <- paste(readLines(file.path(path, "app.R")), collapse = "\n")
  expect_true(grepl("Slow Sample App", content))
})

test_that("data_module_template returns character", {
  tmpl <- data_module_template("test")
  expect_type(tmpl, "character")
  expect_true(grepl("moduleServer", tmpl))
})
