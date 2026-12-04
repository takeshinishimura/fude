test_that("read_ikasudb() checks the reference year from a MAFF filename", {
  input_dir <- tempfile()
  dir.create(input_dir)
  on.exit(unlink(input_dir, recursive = TRUE), add = TRUE)
  path <- file.path(input_dir, "IA0001_2023_2020_38.csv")
  writeLines(c("KEY,value", "3820701019,42"), path)

  old <- sf::st_sf(
    key = "3820701019",
    rcom_reference_year = 2020L,
    geometry = sf::st_sfc(sf::st_point(c(0, 0)), crs = 4326)
  )
  recent <- old
  recent$rcom_reference_year <- 2025L

  result <- read_ikasudb(old, path)
  expect_identical(result$value, 42)
  expect_identical(result$rcom_reference_year, 2020L)
  expect_identical(read_ikasudb(old, path, rcom_reference_year = 2020L), result)
  expect_warning(
    result_recent <- read_ikasudb(recent, path),
    "reference years differ.*Statistics: 2020.*Boundaries: 2025.*Joining by `key`"
  )
  expect_identical(result_recent$value, 42)
  expect_identical(result_recent$rcom_reference_year, 2025L)
  expect_error(read_ikasudb(recent, path, rcom_reference_year = 2025L), "conflicts.*2020")
  expect_error(read_ikasudb(list(old, recent), path), "single.*reference year.*2020, 2025")

  other <- old
  other$key <- "0320310010"
  merged <- read_ikasudb(list(old, other), path)
  expect_identical(merged$key, c(old$key, other$key))
  expect_identical(merged$value, c(42, NA_real_))

  old$rcom_reference_year <- NULL
  expect_identical(read_ikasudb(old, path)$value, 42)
})

test_that("read_ikasudb() accepts an explicit reference year for renamed files", {
  path <- tempfile("statistics_", fileext = "_2023_2020_38.csv")
  on.exit(unlink(path), add = TRUE)
  writeLines(c("KEY,value", "3820701019,42"), path)

  boundary <- sf::st_sf(
    key = "3820701019",
    rcom_reference_year = 2025L,
    geometry = sf::st_sfc(sf::st_point(c(0, 0)), crs = 4326)
  )

  expect_identical(read_ikasudb(boundary, path)$value, 42)
  expect_identical(read_ikasudb(boundary, path, rcom_reference_year = "2025")$value, 42)
  expect_warning(
    result <- read_ikasudb(boundary, path, rcom_reference_year = 2020L),
    "reference years differ.*Statistics: 2020.*Boundaries: 2025"
  )
  expect_identical(result$value, 42)
  expect_error(
    read_ikasudb(boundary, path, rcom_reference_year = c(2020L, 2025L)),
    "single four-digit year"
  )
})
