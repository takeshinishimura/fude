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
