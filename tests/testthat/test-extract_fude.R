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

  expect_match(unique(extract_fude(d, issue_year = 2022)$local_government_cd)[1], "261025")
  expect_match(unique(extract_fude(d, issue_year = 2021)$local_government_cd), "261033")
  expect_error(extract_fude(d, year = 2022), "unused argument")
})

test_that("extract_fude() finds a community added in the 2025 reference data", {
  d <- sf::st_sf(
    polygon_uuid = "ikegami-takane",
    key = "1120218001",
    issue_year = 2026L,
    rcom_reference_year = 2025L,
    geometry = sf::st_sfc(sf::st_point(c(0, 0)), crs = 4326)
  )

  result <- extract_fude(d, city = "熊谷市", rcom = "^池上高根$")

  expect_identical(result$polygon_uuid, "ikegami-takane")
  expect_identical(result$rcom_reference_year, 2025L)
})

test_that("extract_fude() matches community names within each reference year", {
  point <- sf::st_point(c(0, 0))
  d <- sf::st_sf(
    polygon_uuid = c("old-basis", "new-basis"),
    key = rep("3820701019", 2L),
    issue_year = c(2025L, 2026L),
    rcom_reference_year = c(2020L, 2025L),
    geometry = sf::st_sfc(point, point, crs = 4326)
  )

  old_name <- extract_fude(d, city = "大洲市", rcom = "^柚木町$")
  new_name <- extract_fude(d, city = "大洲市", rcom = "^柚木$")

  expect_identical(old_name$polygon_uuid, "old-basis")
  expect_identical(old_name$rcom_reference_year, 2020L)
  expect_identical(new_name$polygon_uuid, "new-basis")
  expect_identical(new_name$rcom_reference_year, 2025L)
})

test_that("extract_fude() normalizes community keys before combining layers", {
  numeric_layer <- data.frame(
    polygon_uuid = c("target", "other-community"),
    KEY = c(110101001, 110101002),
    rcom_reference_year = 2025L
  )
  text_layer <- data.frame(
    polygon_uuid = "target-text",
    key = " 0110101001 ",
    rcom_reference_year = 2025L
  )

  expect_warning(
    result <- extract_fude(list(numeric_layer, text_layer), city = "011011", rcom = "^幌南$"),
    NA
  )
  expect_identical(result$polygon_uuid, c("target", "target-text"))
  expect_identical(result$key, rep("0110101001", 2L))
  expect_identical(result$local_government_cd, rep("011011", 2L))
})

test_that("extract_fude() warns only when a fine search returns unkeyed parcels", {
  keyed <- data.frame(
    polygon_uuid = c("target", "other-community", "blank", "missing", "no-code"),
    KeY = c("0110101001", "0110101002", " \t", NA, "\u3000"),
    local_government_cd = c(11011, 11011, 11011, 11011, NA),
    rcom_reference_year = 2025L
  )
  legacy <- data.frame(
    polygon_uuid = c("legacy", "other-city"),
    local_government_cd = c("011011", "011029"),
    rcom_reference_year = 2025L
  )
  layers <- list(keyed, legacy)

  expect_warning(
    result <- extract_fude(layers, city = "011011", rcom = "^幌南$"),
    "filtered only by municipality"
  )
  expect_identical(result$polygon_uuid, c("target", "blank", "missing", "legacy"))
  expect_identical(result$key, c("0110101001", NA, NA, NA))

  expect_warning(city_result <- extract_fude(layers, city = "011011"), NA)
  expect_identical(city_result$polygon_uuid, c("target", "other-community", "blank", "missing", "legacy"))

  expect_warning(
    empty <- extract_fude(layers, city = "011011", rcom = "^no matching community$"),
    NA
  )
  expect_equal(nrow(empty), 0L)
})

test_that("extract_fude() identifies ambiguous and invalid keys", {
  data <- data.frame(
    polygon_uuid = "parcel",
    key = 110101001.5,
    local_government_cd = "011011",
    rcom_reference_year = 2025L
  )
  expect_error(extract_fude(data, city = "011011"), "ten-character.*row")

  data$KEY <- "0110101001"
  expect_error(extract_fude(data, city = "011011"), "only one `key` column")
})
