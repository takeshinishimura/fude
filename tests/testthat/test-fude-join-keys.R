test_that("read_ikasudb() reads a named CSV key and retains boundary rows", {
  path <- tempfile(fileext = ".csv")
  on.exit(unlink(path), add = TRUE)

  writeLines(c(
    "a,b,c,d,e,KeY,VALUE",
    "1,2,3,4,5,3820101001,42",
    "1,2,3,4,5,0320310010,x",
    "1,2,3,4,5,01211-9-99,7"
  ), path)

  point <- sf::st_sfc(sf::st_point(c(0, 0)), crs = 4326)
  boundary <- list(
    sf::st_sf(key = 3820101001, geometry = point),
    sf::st_sf(key = "0320310010", geometry = point),
    sf::st_sf(key = "0320310010", geometry = point),
    sf::st_sf(key = "4020200001", geometry = point),
    sf::st_sf(key = "01211-9-99", geometry = point)
  )

  result <- read_ikasudb(boundary, path)
  expect_s3_class(result, "sf")
  expect_identical(result$key, c("3820101001", "0320310010", "0320310010", "4020200001", "01211-9-99"))
  expect_identical(result$VALUE, c(42, 0, 0, NA_real_, 7))

  writeLines(c("KEY,VALUE", "0320310010,41", " 0320310010 ,42"), path)
  expect_error(read_ikasudb(boundary, path), "Duplicate.*0320310010")

  writeLines(c("KEY,key,VALUE", "0320310010,0320310010,42"), path)
  expect_error(read_ikasudb(boundary, path), "exactly one.*KEY")
})

test_that("numeric key cells can recover a leading zero", {
  normalized <- normalize_fude_keys(
    data.frame(key = I(list(320310010, "3820101001", "0320310010"))),
    "the input file"
  )
  expect_identical(normalized$key, c("0320310010", "3820101001", "0320310010"))
  expect_error(
    normalize_fude_keys(data.frame(key = "320310010"), "the input file"),
    "ten-character.*row"
  )
  expect_error(
    normalize_fude_keys(data.frame(key = 320310010.5), "the input file"),
    "ten-character.*row"
  )
})

test_that("historical name lookup adds attributes without adding boundary rows", {
  boundary <- sf::st_sf(
    key = rep("0320310010", 2L),
    geometry = sf::st_sfc(sf::st_point(c(0, 0)), sf::st_point(c(1, 1)), crs = 4326)
  )
  result <- add_boundary_names(boundary, boundary_type = 1, rcom_reference_year = 2010)
  expect_identical(result$key, boundary$key)
  expect_identical(sf::st_geometry(result), sf::st_geometry(boundary))
  expect_identical(result$rcom_romaji, c("Senzai", "Senzai"))
})

test_that("complementary name lookups are resolved and conflicting values are identified", {
  lookup <- data.frame(
    key = rep("0320310010", 3L),
    city_romaji = c("", "Ofunato", "Ofunato"),
    rcom_romaji = c("Senzai", NA_character_, "Senzai")
  )
  resolved <- collapse_boundary_names(lookup)
  expect_equal(nrow(resolved), 1L)
  expect_identical(resolved$city_romaji, "Ofunato")
  expect_identical(resolved$rcom_romaji, "Senzai")

  lookup$rcom_romaji[3L] <- "Different"
  expect_error(collapse_boundary_names(lookup), "Conflicting values.*rcom_romaji.*0320310010")
})
