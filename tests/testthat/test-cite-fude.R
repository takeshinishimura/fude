test_that("cite_fude() collects distinct years from nested data frames", {
  polygons <- list(
    data.frame(issue_year = factor(c("2026", "2025"), levels = c("2026", "2025"))),
    data.frame(issue_year = c(" 2025 ", "", NA_character_))
  )
  boundaries <- list(
    data.frame(boundary_data_year = c(2025L, 2020L, NA_integer_)),
    data.frame(boundary_data_year = "2025")
  )

  citation <- cite_fude(list(polygons, boundaries))
  expect_named(citation, c("ja", "en"))
  expect_match(citation$ja, "2025\uFF0C2026\u5E74\u5EA6\u516C\u958B", fixed = TRUE)
  expect_match(citation$ja, "2020\uFF0C2025\u5E74\u5EA6", fixed = TRUE)
  expect_identical(
    citation$en,
    paste0(
      'Adapted from "Fude Polygon Data (released in FY 2025, 2026)" and ',
      '"Agricultural Community Boundary Data (FY 2020, 2025)", ',
      "published by the Ministry of Agriculture, Forestry and Fisheries."
    )
  )
})

test_that("cite_fude() cites only datasets with a known year", {
  expect_identical(
    cite_fude(data.frame(issue_year = NA_integer_, boundary_data_year = 2025L)),
    cite_fude(data.frame(boundary_data_year = 2025L))
  )
  expect_identical(
    cite_fude(list(data.frame(issue_year = 2026L), data.frame(boundary_data_year = " "))),
    cite_fude(data.frame(issue_year = 2026L))
  )
  expect_error(cite_fude(data.frame(issue_year = character())), "at least one known")
  expect_error(cite_fude(list(data.frame(boundary_data_year = NA_integer_))), "at least one known")
  expect_error(cite_fude(2026L), "must be a data frame or a list")
})

test_that("cite_fude() includes the statistics source alongside the boundary source", {
  input_dir <- tempfile()
  dir.create(input_dir)
  on.exit(unlink(input_dir, recursive = TRUE), add = TRUE)
  filename <- "IA0001_2023_2020_38.csv"
  path <- file.path(input_dir, filename)
  writeLines(c("KEY,value", "3820701019,42"), path)

  boundary <- sf::st_sf(
    key = "3820701019", rcom_year = 2025L, boundary_data_year = 2026L,
    geometry = sf::st_sfc(sf::st_point(c(0, 0)), crs = 4326)
  )
  expect_warning(joined <- read_ikasudb(boundary, path), "reference years differ")
  map_data <- dplyr::mutate(dplyr::filter(joined, .data$value == 42), label = "parcel")
  citation <- cite_fude(map_data)

  expect_identical(
    citation$en,
    paste0(
      'Adapted from "Agricultural Community Boundary Data (FY 2026)" and ',
      '"Local Agriculture Database (Ikasu DB, IA0001_2023_2020_38.csv, ',
      'source data year 2023, agricultural community reference year 2020)", ',
      "published by the Ministry of Agriculture, Forestry and Fisheries."
    )
  )
  expect_match(citation$ja, "地域の農業を見て・知って・活かすDB", fixed = TRUE)
  expect_match(citation$ja, "原典年次 2023年、2020年農業集落基準", fixed = TRUE)
  expect_match(citation$ja, filename, fixed = TRUE)
  expect_identical(cite_fude(list(list(joined), map_data)), citation)
})

test_that("cite_fude() retains each joined source and omits unknown years", {
  input_dir <- tempfile()
  dir.create(input_dir)
  on.exit(unlink(input_dir, recursive = TRUE), add = TRUE)
  renamed <- file.path(input_dir, "renamed.csv")
  official <- file.path(input_dir, "SA1066_2020_2020_38.csv")
  writeLines(c("KEY,first_value", "3820701019,42"), renamed)
  writeLines(c("KEY,second_value", "3820701019,24"), official)
  boundary <- sf::st_sf(
    key = "3820701019", rcom_year = 2020L,
    geometry = sf::st_sfc(sf::st_point(c(0, 0)), crs = 4326)
  )

  first <- read_ikasudb(boundary, renamed, rcom_year = 2020L)
  expect_match(cite_fude(first)$en, "renamed.csv, agricultural community reference year 2020)", fixed = TRUE)
  unknown_years <- read_ikasudb(boundary, renamed)
  expect_match(cite_fude(unknown_years)$en, "Ikasu DB, renamed.csv)", fixed = TRUE)

  second <- read_ikasudb(first, official)
  expect_match(cite_fude(second)$en, "renamed.csv, agricultural community reference year 2020)", fixed = TRUE)
  expect_match(cite_fude(second)$en, "SA1066_2020_2020_38.csv, source data year 2020", fixed = TRUE)
})
