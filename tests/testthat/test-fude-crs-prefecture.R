test_that("prefecture inputs are normalized before boundary files are located", {
  names <- c("\u3000\u9e7f\u5150\u5cf6\u770c", "\u5317\u6d77\u9053", "\u611b\u5a9b", "38",
             "382019", "01", "01211-9-99")
  expect_identical(fude_to_pref_code(names), c("46", "01", "38"))
  expect_identical(fude_to_pref_code(c(1L, 46L, 1L)), c("01", "46"))
  expect_identical(fude_to_pref_code(list(
    data.frame(local_government_cd = 12119L),
    data.frame(local_government_cd = "382019")
  )), c("01", "38"))
  expect_error(fude_to_pref_code("99"), "Invalid prefecture")

  no_files <- tempfile()
  expect_error(
    read_boundary("\u9e7f\u5150\u5cf6\u770c", path = no_files, quiet = TRUE),
    "MA0001_2025_2025_46\\.zip"
  )
  expect_error(read_boundary(1L, path = no_files, quiet = TRUE), "MA0001_2025_2025_01\\.zip")
})

test_that("CRS transformations compare definitions and check missing CRS", {
  points <- sf::st_sfc(sf::st_point(c(132.8, 33.8)), crs = 4326)
  custom <- sf::st_crs("+proj=aeqd +lat_0=36 +lon_0=138 +datum=WGS84 +units=m +type=crs")
  expect_identical(transform_fude_crs(points, "EPSG:4326"), points)

  converted <- transform_fude_crs(points, custom)
  expect_true(is.na(sf::st_crs(converted)$epsg))
  expect_true(sf::st_crs(converted) == custom)
  expect_equal(sf::st_coordinates(converted), sf::st_coordinates(sf::st_transform(points, custom)))
  expect_identical(transform_fude_crs(converted, custom$wkt), converted)

  unknown <- sf::st_set_crs(points, sf::NA_crs_)
  expect_identical(transform_fude_crs(unknown, NULL), unknown)
  expect_error(transform_fude_crs(unknown, 4326), "CRS must be defined")
  expect_error(transform_fude_crs(points, sf::NA_crs_), "CRS must be defined")
})

test_that("combine_fude() allows the same custom CRS and rejects missing or mismatched CRS", {
  custom <- sf::st_crs("+proj=aeqd +lat_0=36 +lon_0=138 +datum=WGS84 +units=m +type=crs")
  ring <- cbind(c(0, 1, 1, 0, 0), c(0, 0, 1, 1, 0))
  area <- sf::st_polygon(list(ring))
  b <- sf::st_sf(
    key = "3820701019", pref = "38", city = "207", kcity = "01", rcom = "019",
    city_name = "\u5927\u6d32\u5e02", kcity_name = "\u5927\u6d32\u5e02", rcom_reference_year = 2020L,
    geometry = sf::st_sfc(area, crs = custom$wkt)
  )
  polygons <- sf::st_sf(
    key = b$key, rcom_reference_year = 2020L, issue_year = 2022L, polygon_uuid = "one",
    geometry = sf::st_sfc(area, crs = custom)
  )

  out <- suppressMessages(combine_fude(polygons, list(b), "382078", issue_year = 2022L))
  expect_identical(out$fude$polygon_uuid, "one")
  expect_true(sf::st_crs(out$fude) == custom)

  other <- sf::st_transform(b, "+proj=aeqd +lat_0=35 +lon_0=138 +datum=WGS84 +units=m +type=crs")
  expect_error(combine_fude(polygons, other, "382078", issue_year = 2022L), "inconsistent")

  no_polygon_crs <- sf::st_set_crs(polygons, sf::NA_crs_)
  no_boundary_crs <- sf::st_set_crs(b, sf::NA_crs_)
  expect_error(combine_fude(no_polygon_crs, no_boundary_crs, "382078", issue_year = 2022L), "defined CRS")
})

test_that("combine_fude() projects recorded longitude and latitude into the parcel CRS", {
  ring <- cbind(c(132, 133, 133, 132, 132), c(33, 33, 34, 34, 33))
  geometry <- sf::st_sfc(sf::st_polygon(list(ring)), crs = "OGC:CRS84") |>
    sf::st_transform(3857)
  boundary <- sf::st_sf(key = "3820701019", rcom_reference_year = 2025L, geometry = geometry)
  parcels <- sf::st_sf(
    key = boundary$key, polygon_uuid = c("recorded", "computed"), rcom_reference_year = 2025L,
    point_lng = c(132.25, NA_real_), point_lat = c(33.25, NA_real_),
    geometry = geometry[c(1L, 1L)]
  )

  result <- suppressMessages(combine_fude(parcels, boundary, city = "382078"))$fude
  recorded <- sf::st_sfc(sf::st_point(c(132.25, 33.25)), crs = "OGC:CRS84")
  expected <- c(sf::st_transform(recorded, 3857), sf::st_centroid(geometry))

  expect_true(sf::st_crs(result$centroid) == sf::st_crs(result))
  expect_equal(sf::st_coordinates(result$centroid), sf::st_coordinates(expected))
  expect_identical(result$point_lng, parcels$point_lng)
  expect_identical(result$point_lat, parcels$point_lat)
})
