reference_year_boundary <- function(key, name, year) {
  ring <- rbind(c(0, 0), c(1, 0), c(1, 1), c(0, 1), c(0, 0))

  sf::st_sf(
    key = key,
    rcom = substr(key, 8L, 10L),
    rcom_name = name,
    rcom_reference_year = year,
    geometry = sf::st_sfc(sf::st_polygon(list(ring)), crs = 3857)
  )
}

test_that("community romaji normalizes fullwidth characters and preserves accents", {
  communities <- fude::rcom_id_table

  fullwidth <- "[\u2212\u2460\u2461\u3000\u3001\u301c\u30fb\uff01-\uff5e]"
  expect_false(any(grepl(fullwidth, communities$rcom_romaji)))
  expect_true("Chuuou2, Chuuouchou1" %in% communities$rcom_romaji[communities$key == "0145600035"])
  expect_true("Kamedaoomori, Jinkawa" %in% communities$rcom_romaji[communities$key == "0120203008"])
  expect_true("Minehama(000)-(001)" %in% communities$rcom_romaji[communities$key == "0169400001"])
  expect_true("Aokidai11-1" %in% communities$rcom_romaji[communities$key == "1120301067"])
  expect_true("Yamahana1\uff652" %in% communities$rcom_romaji[communities$key == "0120601009"])
  expect_true("Maeobata1ku1" %in% communities$rcom_romaji[communities$key == "3520401014"])
  expect_true("L\u00e8 \u3005 G\u01d4" %in% communities$rcom_romaji[communities$key == "3521505011"])
})

test_that("read_boundary() checks the reference year before looking for a ZIP", {
  supported_years <- sort(unique(fude::rcom_year_id$rcom_reference_year))
  missing_directory <- tempfile()
  invalid_years <- list(
    NULL, NA_integer_, numeric(), supported_years, max(supported_years) + 1L,
    min(supported_years) + 0.5, "unknown"
  )
  year_error <- paste0("must be one of: ", paste(supported_years, collapse = ", "))

  for (year in invalid_years) {
    expect_error(read_boundary("38", rcom_reference_year = year, path = missing_directory), year_error)
  }

  for (year in supported_years) {
    expect_error(
      read_boundary("38", rcom_reference_year = year, path = missing_directory),
      sprintf("MA0001_%s_%s_38\\.zip", year, year)
    )
  }

  expect_error(
    read_boundary("38", boundary_year = 2023L, rcom_reference_year = "2020", path = missing_directory),
    "MA0001_2023_2020_38\\.zip"
  )
})

test_that("read_boundary() reads the same archive from a directory or the download cache", {
  skip_if(Sys.which("zip") == "", "zip command is required to create the archive fixture")

  cache <- tempfile("boundary-cache-")
  dir.create(cache)
  old_wd <- setwd(cache)
  on.exit({
    setwd(old_wd)
    unlink(cache, recursive = TRUE)
  }, add = TRUE)

  ring <- rbind(c(132, 33), c(133, 33), c(133, 34), c(132, 34), c(132, 33))
  boundary <- sf::st_sf(
    key = "3820701019", pref = "38", city = "207", kcity = "01", rcom = "019",
    pref_name = "Ehime", city_name = "Ozu", kcity_name = "Ozu", rcom_name = "Yunoki",
    geometry = sf::st_sfc(sf::st_polygon(list(ring)), crs = 4326)
  )
  sf::st_write(boundary, "boundary.shp", quiet = TRUE)
  utils::zip("MA0001_2025_2025_38.zip", list.files(pattern = "^boundary[.]"), flags = "-q")

  local <- fude::read_boundary("38", path = cache, quiet = TRUE)
  expect_named(local, "MA0001_2025_2025_38")
  expect_identical(local[[1L]]$key, "3820701019")
  expect_identical(local[[1L]]$rcom_reference_year, 2025L)
  expect_identical(fude::read_boundary("38", quiet = TRUE), local)
})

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

  old$rcom_reference_year <- NULL
  expect_identical(extract_ozu_boundary(old, "^\u67da\u6728\u753a$")$rcom_name, old$rcom_name)
})

test_that("extract_boundary() and combine_fude() find new communities", {
  b <- reference_year_boundary("1120218001", "\u6c60\u4e0a\u9ad8\u6839", 2025L)
  city <- "\u718a\u8c37\u5e02"
  rcom <- paste0("^", b$rcom_name, "$")
  d <- sf::st_sf(
    key = b$key,
    rcom_reference_year = b$rcom_reference_year,
    issue_year = 2026L,
    polygon_uuid = "ikegami-takane",
    geometry = sf::st_geometry(b)
  )

  extracted <- suppressMessages(extract_boundary(b, city = city, rcom = rcom))
  combined <- suppressMessages(combine_fude(d, list(b), city, rcom = rcom, issue_year = 2026L))

  expect_identical(extracted$key, b$key)
  expect_identical(extracted$rcom_reference_year, 2025L)
  expect_identical(combined$fude$polygon_uuid, d$polygon_uuid)
  expect_identical(combined$fude$rcom_reference_year, 2025L)
  expect_identical(combined$rcom$key, b$key)
})

test_that("extract_boundary() matches mixed boundary levels by region", {
  matsuyama <- reference_year_boundary("3820102001", "Matsuyama", 2025L)
  ozu_former <- reference_year_boundary("3820701000", NA_character_, 2025L)
  ozu_city <- reference_year_boundary("3820700000", NA_character_, 2025L)
  imabari <- reference_year_boundary("3820200000", NA_character_, 2025L)

  selected <- suppressMessages(extract_boundary(
    list(matsuyama, ozu_former, ozu_city, imabari), city = c("382019", "382078", "382027")
  ))
  expect_identical(selected$key, c(matsuyama$key, imabari$key, ozu_former$key))

  other <- reference_year_boundary("3820701018", "Other", 2025L)
  expect_error(
    extract_boundary(list(other, ozu_former, ozu_city), city = "382078", rcom = "^\u67da\u6728$"),
    "Can't find the target boundary"
  )
})

test_that("extract_boundary() keeps supplied keys when no filter is given", {
  boundary <- reference_year_boundary(" 3820199998 ", "Local boundary", 2025L)
  boundary$rcom <- NULL
  expect_identical(suppressMessages(extract_boundary(boundary))$key, "3820199998")
})

test_that("extract_boundary() carries unambiguous years into aggregated layers", {
  matsuyama <- reference_year_boundary("3820102001", "Matsuyama", 2025L)
  ozu <- reference_year_boundary("3820701019", "Ozu", 2025L)
  matsuyama$boundary_year <- 2025L
  ozu$boundary_year <- 2026L

  selected <- suppressMessages(extract_boundary(list(matsuyama, ozu), layer = TRUE))
  expect_identical(selected$rcom_union$rcom_reference_year, 2025L)
  expect_identical(selected$rcom_union$boundary_year, NA_integer_)
  expect_identical(selected$pref$boundary_year, NA_integer_)
  expect_identical(selected$city$boundary_year, c(2025L, 2026L))
  expect_identical(selected$kcity$boundary_year, c(2025L, 2026L))

  one_city <- suppressMessages(extract_boundary(list(matsuyama, ozu), city = "382078", layer = TRUE))
  expect_identical(as.character(one_city$city$flag), c("0", "1"))
  expect_identical(as.character(one_city$kcity$flag), c("0", "1"))
  expect_false("fill" %in% names(one_city$city))
  expect_identical(as.character(bind_fude(one_city, one_city)$city$flag), "1")
})

test_that("combine_fude() warns and keeps matching keys across reference years", {
  b <- reference_year_boundary("3820701019", "\u67da\u6728", 2025L)
  d <- sf::st_sf(
    key = c(b$key, "3820701999"),
    rcom_reference_year = 2020L,
    issue_year = 2025L,
    polygon_uuid = c("matching", "outside-selection"),
    geometry = sf::st_geometry(b)[c(1L, 1L)]
  )

  expect_warning(
    result <- suppressMessages(combine_fude(d, list(b), "382078")),
    "reference years differ.*2020.*2025"
  )
  expect_identical(result$fude$polygon_uuid, "matching")
  expect_identical(result$fude$rcom_name, b$rcom_name)
  expect_identical(result$fude$rcom_reference_year, 2020L)
  expect_identical(result$rcom$rcom_reference_year, 2025L)
  expect_identical(summarise_boundary(result$fude, level = "rcom", format = "table")$rcom_reference_year, "2020")

  d$rcom_reference_year <- NULL
  unknown <- suppressMessages(combine_fude(d, list(b), "382078"))
  expect_identical(unknown$fude$rcom_reference_year, NA_integer_)
  expect_identical(summarise_fude(unknown, format = "table")$boundary_rcom_reference_year, 2025L)

  expect_error(
    suppressMessages(combine_fude(d[2L, ], list(b), "382078")),
    "No Fude Polygon keys match the selected boundaries"
  )
})
