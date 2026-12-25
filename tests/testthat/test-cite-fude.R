test_that("cite_fude() collects distinct years from nested data frames", {
  polygons <- list(
    data.frame(issue_year = factor(c("2026", "2025"), levels = c("2026", "2025"))),
    data.frame(issue_year = c(" 2025 ", "", NA_character_))
  )
  boundaries <- list(
    data.frame(boundary_year = c(2025L, 2020L, NA_integer_)),
    data.frame(boundary_year = "2025")
  )

  citation <- cite_fude(list(polygons, boundaries))
  expect_named(citation, c("ja", "en"))
  expect_identical(
    citation$ja,
    c("農林水産省「筆ポリゴンデータ（2025，2026年度公開）」", "農林水産省「農業集落境界データ（2020，2025年度）」")
  )
  expect_identical(
    citation$en,
    c(
      'Ministry of Agriculture, Forestry and Fisheries, "Fude Polygon Data (released in FY 2025, 2026)"',
      'Ministry of Agriculture, Forestry and Fisheries, "Agricultural Community Boundary Data (FY 2020, 2025)"'
    )
  )
})

test_that("cite_fude() cites only datasets with a known year", {
  expect_identical(
    cite_fude(data.frame(issue_year = NA_integer_, boundary_year = 2025L)),
    cite_fude(data.frame(boundary_year = 2025L))
  )
  expect_identical(
    cite_fude(list(data.frame(issue_year = 2026L), data.frame(boundary_year = " "))),
    cite_fude(data.frame(issue_year = 2026L))
  )
  expect_error(cite_fude(data.frame(issue_year = character())), "at least one known")
  expect_error(cite_fude(list(data.frame(boundary_year = NA_integer_))), "at least one known")
  expect_error(cite_fude(2026L), "must be a data frame or a list")
})

test_that("cite_fude() cites land improvement project polygons from their columns", {
  project <- data.frame(uuid = "a", data_year = 2024L, rcom_year = 2025L)
  citation <- cite_fude(project)

  expect_identical(
    citation$ja,
    "農林水産省「土地改良事業ポリゴンデータ（原典年次 2024年、2025年農業集落基準）」"
  )
  expect_identical(
    citation$en,
    paste0(
      'Ministry of Agriculture, Forestry and Fisheries, "Land Improvement Project Polygon Data ',
      '(source data year 2024, agricultural community reference year 2025)"'
    )
  )
  expect_identical(cite_fude(list(list(project), project)), citation)
  expect_error(cite_fude(project["data_year"]), "at least one known")
  expect_error(cite_fude(data.frame(uuid = "a", data_year = " ")), "at least one known")
})

test_that("cite_fude() distinguishes project types with the same years", {
  national <- data.frame(uuid = "a", n_tiku_code = "07380003", data_year = 2024L, rcom_year = 2025L)
  prefectural <- national
  names(prefectural)[names(prefectural) == "n_tiku_code"] <- "P_TIKU_CODE"

  expect_identical(
    cite_fude(national)$ja,
    "農林水産省「土地改良事業（国営）ポリゴンデータ（原典年次 2024年、2025年農業集落基準）」"
  )
  combined <- cite_fude(dplyr::bind_rows(national, prefectural, national))
  expect_identical(
    combined$ja,
    c(
      "農林水産省「土地改良事業（国営）ポリゴンデータ（原典年次 2024年、2025年農業集落基準）」",
      "農林水産省「土地改良事業（都道府県営）ポリゴンデータ（原典年次 2024年、2025年農業集落基準）」"
    )
  )
  expect_identical(
    combined$en,
    paste0(
      'Ministry of Agriculture, Forestry and Fisheries, "Land Improvement Project Polygon Data (',
      c("national projects, ", "prefectural projects, "),
      'source data year 2024, agricultural community reference year 2025)"'
    )
  )
  expect_identical(combined, cite_fude(list(national, prefectural)))
})

test_that("cite_fude() also recognizes earlier and filename-based project metadata", {
  project <- data.frame(uuid = "a", data_year = 2024L, rcom_year = 2025L)
  older <- transform(project, project_type = "national")
  named <- list("MC0001_2024_2025_38.fgb" = project["uuid"])
  expect_identical(cite_fude(list(list(named))), cite_fude(older))
  expect_identical(
    cite_fude(transform(project, n_tiku_code = "123", p_tiku_code = "456")),
    cite_fude(project)
  )
  expect_identical(
    cite_fude(transform(project, n_tiku_code = "123", p_tiku_code = " ")),
    cite_fude(older)
  )
})

test_that("cite_fude() keeps project year pairs alongside other sources", {
  project <- data.frame(
    uuid = c("a", "b", "c"), data_year = c(" 2024 ", "2026", " "), rcom_year = c(2020L, 2025L, 2025L)
  )
  polygons <- data.frame(issue_year = 2026L)
  boundaries <- data.frame(boundary_year = 2025L)
  citation <- cite_fude(list(polygons, list(project, boundaries)))

  expect_identical(
    citation$en,
    paste0(
      "Ministry of Agriculture, Forestry and Fisheries, ",
      c(
        '"Fude Polygon Data (released in FY 2026)"',
        '"Agricultural Community Boundary Data (FY 2025)"',
        '"Land Improvement Project Polygon Data (source data year 2024, agricultural community reference year 2020)"',
        '"Land Improvement Project Polygon Data (source data year 2026, agricultural community reference year 2025)"',
        '"Land Improvement Project Polygon Data (agricultural community reference year 2025)"'
      )
    )
  )
  expect_match(
    cite_fude(project[1L, c("uuid", "data_year")])$en,
    "Land Improvement Project Polygon Data (source data year 2024)", fixed = TRUE
  )
})

test_that("cite_fude() includes the statistics source alongside the boundary source", {
  input_dir <- tempfile()
  dir.create(input_dir)
  on.exit(unlink(input_dir, recursive = TRUE), add = TRUE)
  filename <- "IA0001_2023_2020_38.csv"
  path <- file.path(input_dir, filename)
  writeLines(c("KEY,value", "3820701019,42"), path)

  boundary <- sf::st_sf(
    key = "3820701019", rcom_year = 2025L, boundary_year = 2026L,
    geometry = sf::st_sfc(sf::st_point(c(0, 0)), crs = 4326)
  )
  expect_warning(joined <- read_ikasudb(boundary, path), "reference years differ")
  map_data <- dplyr::mutate(dplyr::filter(joined, .data$value == 42), label = "parcel")
  citation <- cite_fude(map_data)

  expect_identical(
    citation$en,
    paste0(
      "Ministry of Agriculture, Forestry and Fisheries, ",
      c(
        '"Agricultural Community Boundary Data (FY 2026)"',
        paste0(
          '"Local Agriculture Database (Ikasu DB, IA0001_2023_2020_38.csv, ',
          'source data year 2023, agricultural community reference year 2020)"'
        )
      )
    )
  )
  expect_identical(
    citation$ja,
    c(
      "農林水産省「農業集落境界データ（2026年度）」",
      "農林水産省「地域の農業を見て・知って・活かすDB（IA0001_2023_2020_38.csv、原典年次 2023年、2020年農業集落基準）」"
    )
  )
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
  second_citations <- cite_fude(second)$en
  expect_length(second_citations, 2L)
  expect_match(second_citations[[1L]], "renamed.csv, agricultural community reference year 2020)", fixed = TRUE)
  expect_match(second_citations[[2L]], "SA1066_2020_2020_38.csv, source data year 2020", fixed = TRUE)
})
