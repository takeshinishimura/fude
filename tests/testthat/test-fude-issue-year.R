test_that("legacy ZIP members provide the issue year for each layer", {
  path <- system.file("extdata", "castle.zip", package = "fude")
  d <- read_fude(path, quiet = TRUE)

  expect_identical(
    vapply(d, \(x) unique(x$issue_year), integer(1)),
    c("2021_382019" = 2021L, "2022_382019" = 2022L, "2022_382078" = 2022L)
  )
  expect_identical(ls_fude(d)$issue_year, c(2021L, 2022L, 2022L))
  expect_equal(nrow(extract_fude(d, year = 2022L)), 2L)
  expect_equal(nrow(extract_fude(d, year = 2026L)), 0L)
})

test_that("saved named layers recover missing years without overwriting recorded years", {
  x <- sf::st_sf(
    polygon_uuid = c("recorded", "inferred"),
    issue_year = c(2021L, NA_integer_),
    geometry = sf::st_sfc(sf::st_point(c(0, 0)), sf::st_point(c(1, 0)), crs = 4326)
  )
  d <- list("2022_382019" = x)

  expect_identical(extract_fude(d, year = 2022L)$polygon_uuid, "inferred")
  expect_identical(extract_fude(d, year = 2021L)$polygon_uuid, "recorded")
  summary <- ls_fude(d)
  expect_identical(summary$local_government_cd, rep("382019", 2L))
  expect_identical(summary$rcom_year, rep(NA_integer_, 2L))
})

test_that("ls_fude() counts known and missing reference years together", {
  known <- data.frame(
    polygon_uuid = c("a", "b", "c"),
    issue_year = 2026L,
    local_government_cd = "382019",
    rcom_year = c("2020", "2025", "2025")
  )
  saved <- known[1L, setdiff(names(known), "rcom_year")]
  result <- ls_fude(list(known, saved))

  expect_identical(result$rcom_year, c(2020L, 2025L, NA_integer_))
  expect_identical(result$n, c(1L, 2L, 1L))
})

test_that("combine_fude() applies issue years and keeps both types of polygons", {
  square <- function(x1, x2) {
    ring <- cbind(c(x1, x2, x2, x1, x1), c(0, 0, 2, 2, 0))
    sf::st_sfc(sf::st_polygon(list(ring)), crs = 3857)
  }

  b <- sf::st_sf(
    key = "3820701019", pref = "38", city = "207", kcity = "01", rcom = "019",
    city_name = "\u5927\u6d32\u5e02", kcity_name = "\u5927\u6d32\u5e02", rcom_year = 2020L,
    geometry = square(0, 2)
  )
  keyed <- sf::st_sf(
    key = b$key, rcom_year = 2020L,
    issue_year = 2022L, polygon_uuid = "keyed", geometry = square(0, 2)
  )
  old <- sf::st_sf(
    issue_year = 2022L, local_government_cd = "382078",
    polygon_uuid = "legacy", geometry = square(1, 3)
  )
  prior <- keyed
  prior$issue_year <- 2021L
  prior$polygon_uuid <- "prior"
  city <- "382078"

  result <- suppressMessages(combine_fude(list(prior, keyed, old), list(b), city, year = 2022L))
  expect_setequal(result$fude$polygon_uuid, c("legacy", "keyed"))
  expect_identical(result$fude$issue_year, c(2022L, 2022L))
  expect_identical(result$fude_split$polygon_uuid, "legacy")
  expect_identical(result$fude_split$key, b$key)
  expect_equal(as.numeric(sf::st_area(result$fude_split)), 2)

  expect_error(combine_fude(old, list(b), city, year = 2021L), "issue year 2021")
  expect_error(combine_fude(keyed, list(b), city, year = 2021L), "issue year 2021")

  outside <- old
  sf::st_geometry(outside) <- square(5, 6)
  empty <- suppressMessages(combine_fude(outside, list(b), city, year = 2022L))
  expect_equal(nrow(empty$fude), 0L)
  expect_equal(nrow(empty$fude_split), 0L)
})
