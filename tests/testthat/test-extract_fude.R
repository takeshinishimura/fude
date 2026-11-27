test_that("extract_fude() works", {
  d <- lapply(
    list(
      "2022_261025" = data.frame(issue_year = 2022, polygon_uuid = NA, local_government_cd = "261025"),
      "2022_261033" = data.frame(issue_year = 2022, polygon_uuid = NA, local_government_cd = "261033"),
      "2021_261033" = data.frame(issue_year = 2021, polygon_uuid = NA, local_government_cd = "261033")
    ),
    function(df) {
      df$geometry <- sf::st_sfc(sf::st_point(c(0, 0)), crs = 4326)
      sf::st_as_sf(df)
    }
  )

  expect_match(unique(extract_fude(d, year = 2022)$local_government_cd)[1], "261025")
  expect_match(unique(extract_fude(d, year = 2021)$local_government_cd), "261033")
})

test_that("extract_fude() finds a community added in the 2025 reference data", {
  d <- sf::st_sf(
    polygon_uuid = "ikegami-takane",
    key = "1120218001",
    issue_year = 2026L,
    rcom_year = 2025L,
    geometry = sf::st_sfc(sf::st_point(c(0, 0)), crs = 4326)
  )

  result <- extract_fude(d, city = "熊谷市", rcom = "^池上高根$")

  expect_identical(result$polygon_uuid, "ikegami-takane")
  expect_identical(result$rcom_year, 2025L)
})

test_that("extract_fude() matches community names within each reference year", {
  point <- sf::st_point(c(0, 0))
  d <- sf::st_sf(
    polygon_uuid = c("old-basis", "new-basis"),
    key = rep("3820701019", 2L),
    issue_year = c(2025L, 2026L),
    rcom_year = c(2020L, 2025L),
    geometry = sf::st_sfc(point, point, crs = 4326)
  )

  old_name <- extract_fude(d, city = "大洲市", rcom = "^柚木町$")
  new_name <- extract_fude(d, city = "大洲市", rcom = "^柚木$")

  expect_identical(old_name$polygon_uuid, "old-basis")
  expect_identical(old_name$rcom_year, 2020L)
  expect_identical(new_name$polygon_uuid, "new-basis")
  expect_identical(new_name$rcom_year, 2025L)
})
