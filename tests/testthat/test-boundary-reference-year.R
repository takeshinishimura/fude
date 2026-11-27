reference_year_boundary <- function(key, name, year) {
  ring <- rbind(c(0, 0), c(1, 0), c(1, 1), c(0, 1), c(0, 0))

  sf::st_sf(
    key = key,
    rcom = substr(key, 8L, 10L),
    rcom_name = name,
    rcom_year = year,
    geometry = sf::st_sfc(sf::st_polygon(list(ring)), crs = 3857)
  )
}

test_that("extract_boundary() matches reused keys within the reference year", {
  old <- reference_year_boundary("3820701019", "\u67da\u6728\u753a", 2020L)
  recent <- reference_year_boundary("3820701019", "\u67da\u6728", 2025L)
  extract_ozu_boundary <- function(boundary, rcom) {
    suppressMessages(extract_boundary(boundary, city = "382078", rcom = rcom))
  }

  expect_identical(extract_ozu_boundary(old, "^\u67da\u6728\u753a$")$rcom_name, old$rcom_name)
  expect_identical(extract_ozu_boundary(recent, "^\u67da\u6728$")$rcom_name, recent$rcom_name)
  expect_error(extract_ozu_boundary(recent, "^\u67da\u6728\u753a$"), "Can't find the target boundary")
  expect_error(extract_ozu_boundary(old, "^\u67da\u6728$"), "Can't find the target boundary")
  expect_error(
    extract_ozu_boundary(list(old, recent), ""),
    "single agricultural community reference year"
  )

  old$rcom_year <- NULL
  expect_identical(extract_ozu_boundary(old, "^\u67da\u6728\u753a$")$rcom_name, old$rcom_name)
})

test_that("extract_boundary() and combine_fude() find new communities", {
  b <- reference_year_boundary("1120218001", "\u6c60\u4e0a\u9ad8\u6839", 2025L)
  city <- "\u718a\u8c37\u5e02"
  rcom <- paste0("^", b$rcom_name, "$")
  d <- sf::st_sf(
    key = b$key,
    rcom_year = b$rcom_year,
    issue_year = 2026L,
    polygon_uuid = "ikegami-takane",
    geometry = sf::st_geometry(b)
  )

  extracted <- suppressMessages(extract_boundary(b, city = city, rcom = rcom))
  combined <- suppressMessages(combine_fude(d, list(b), city, rcom = rcom, year = 2026L))

  expect_identical(extracted$key, b$key)
  expect_identical(extracted$rcom_year, 2025L)
  expect_identical(combined$fude$polygon_uuid, d$polygon_uuid)
  expect_identical(combined$fude$rcom_year, 2025L)
  expect_identical(combined$rcom$key, b$key)
})
