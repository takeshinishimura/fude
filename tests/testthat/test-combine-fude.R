combine_fude_fixture_polygon <- function(left, right) {
  ring <- cbind(c(left, right, right, left, left), c(0, 0, 1, 1, 0))
  sf::st_polygon(list(ring))
}

test_that("combine_fude() recalculates split areas and assigns parcels by largest overlap", {
  square <- combine_fude_fixture_polygon
  boundary <- sf::st_sf(
    key = c("3820701001", "3820701002", "3820701003"),
    geometry = sf::st_sfc(square(0, 1), square(1, 2), square(2, 3), crs = 6933)
  )
  parcels <- sf::st_sf(
    polygon_uuid = c("crossing", "tie", "touching"), local_government_cd = "382078",
    issue_year = 2022L,
    geometry = sf::st_sfc(square(0.75, 2), square(0, 2), square(3, 4), crs = 6933)
  )
  parcels$area <- sf::st_area(parcels)
  parcels$a <- as.numeric(units::set_units(parcels$area, "a"))

  result <- suppressMessages(combine_fude(parcels, boundary, city = NULL))
  expect_identical(result$fude$polygon_uuid, c("crossing", "tie"))
  expect_identical(result$fude$key, c("3820701002", "3820701001"))
  expect_equal(result$fude$area, parcels$area[1:2])

  pieces <- result$fude_split
  pieces <- pieces[order(pieces$polygon_uuid, pieces$key), ]
  expect_identical(pieces$key, rep(c("3820701001", "3820701002"), 2L))
  expect_equal(as.numeric(pieces$area), c(0.25, 1, 1, 1))
  expect_equal(pieces$area, sf::st_area(pieces))
  expect_equal(pieces$a, c(0.0025, 0.01, 0.01, 0.01))
})

test_that("combine_fude() retains only the polygonal part of a mixed intersection", {
  square <- combine_fude_fixture_polygon
  boundary <- sf::st_sf(
    key = "3820701001", geometry = sf::st_sfc(square(0, 1), crs = 6933)
  )
  parcel <- sf::st_sf(
    polygon_uuid = "multipart", local_government_cd = "382078", issue_year = 2022L,
    geometry = sf::st_sfc(sf::st_multipolygon(list(square(0.25, 0.75), square(1, 2))), crs = 6933)
  )

  result <- suppressMessages(combine_fude(parcel, boundary, city = NULL))$fude_split
  expect_identical(nrow(result), 1L)
  expect_true(sf::st_is(result, c("POLYGON", "MULTIPOLYGON")))
  expect_equal(as.numeric(sf::st_area(result)), 0.5)
})

test_that("combine_fude() dissolves compatible boundary parts before joining by key", {
  square <- combine_fude_fixture_polygon
  boundary <- sf::st_sf(
    key = "3820701001", rcom_name = c("Community", NA, "Community"), rcom_reference_year = 2025L,
    geometry = sf::st_sfc(square(0, 1), square(1, 2), square(0, 1), crs = 6933)
  )
  parcels <- sf::st_sf(
    key = boundary$key[1L], polygon_uuid = c("a", "b"), rcom_reference_year = 2025L,
    geometry = sf::st_sfc(square(0, 1), square(1, 2), crs = 6933)
  )

  result <- suppressMessages(combine_fude(parcels, boundary, city = NULL))
  expect_identical(result$fude$polygon_uuid, c("a", "b"))
  expect_identical(result$fude$rcom_name, rep("Community", 2L))
  expect_identical(nrow(result$rcom), 1L)
  expect_equal(as.numeric(sf::st_area(result$rcom)), 2)
  expect_equal(unname(result$rcom$x), 1)

  boundary$rcom_name[2L] <- "Different community"
  expect_error(
    suppressMessages(combine_fude(parcels, boundary, city = NULL)),
    "Conflicting values.*rcom_name.*3820701001"
  )
})
