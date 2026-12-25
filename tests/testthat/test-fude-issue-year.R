test_that("legacy ZIP members provide the issue year for each layer", {
  path <- system.file("extdata", "castle.zip", package = "fude")
  d <- read_fude(path, quiet = TRUE)

  expect_identical(
    vapply(d, \(x) unique(x$issue_year), integer(1)),
    c("2021_382019" = 2021L, "2022_382019" = 2022L, "2022_382078" = 2022L)
  )
  expect_identical(ls_fude(d)$issue_year, c(2021L, 2022L, 2022L))
  expect_equal(nrow(extract_fude(d, issue_year = 2022L)), 2L)
  expect_equal(nrow(extract_fude(d, issue_year = 2026L)), 0L)
})

test_that("saved named layers recover missing years without overwriting recorded years", {
  x <- sf::st_sf(
    polygon_uuid = c("recorded", "inferred"),
    issue_year = c(2021L, NA_integer_),
    geometry = sf::st_sfc(sf::st_point(c(0, 0)), sf::st_point(c(1, 0)), crs = 4326)
  )
  d <- list("2022_382019" = x)

  expect_identical(extract_fude(d, issue_year = 2022L)$polygon_uuid, "inferred")
  expect_identical(extract_fude(d, issue_year = 2021L)$polygon_uuid, "recorded")
  summary <- ls_fude(d)
  expect_identical(summary$issue_year, c(2021L, NA_integer_))
  expect_identical(summary$local_government_cd, rep(NA_character_, 2L))
  expect_identical(summary$rcom_year, rep(NA_integer_, 2L))
})

test_that("renamed ZIPs recover the years of individual FlatGeobuf members", {
  skip_if(Sys.which("zip") == "", "zip command is required to create the archive fixture")
  skip_if_not(any(sf::st_drivers()$name == "FlatGeobuf" & sf::st_drivers()$write))

  input_dir <- tempfile()
  dir.create(input_dir)
  old_directory <- setwd(input_dir)
  on.exit({
    setwd(old_directory)
    unlink(input_dir, recursive = TRUE)
  }, add = TRUE)

  current <- "MB0001_2026_2025_11.fgb"
  historical <- "mb0001_2024_2020_38.fgb"
  polygon <- sf::st_polygon(list(rbind(c(0, 0), c(1, 0), c(1, 1), c(0, 1), c(0, 0))))
  layer <- sf::st_sf(
    polygon_uuid = "ikegami-takane", key = "1120218001",
    geometry = sf::st_sfc(polygon, crs = 4326)
  )
  sf::st_write(layer, current, driver = "FlatGeobuf", quiet = TRUE)
  layer$key <- "3820701019"
  sf::st_write(layer, historical, driver = "FlatGeobuf", quiet = TRUE)
  utils::zip("my-copy.zip", c(current, historical), flags = "-q")

  data <- read_fude("my-copy.zip", quiet = TRUE)
  expect_identical(data$MB0001_2026_2025_11$issue_year, 2026L)
  expect_identical(data$MB0001_2026_2025_11$rcom_year, 2025L)
  expect_identical(data$mb0001_2024_2020_38$issue_year, 2024L)
  expect_identical(data$mb0001_2024_2020_38$rcom_year, 2020L)
  selected <- extract_fude(
    data, issue_year = 2026L, city = "\u718a\u8c37\u5e02", rcom = "^\u6c60\u4e0a\u9ad8\u6839$"
  )
  expect_identical(selected$key, "1120218001")

  utils::zip("MB0001_2025_2025_11.zip", current, flags = "-q")
  expect_warning(
    data <- read_fude("MB0001_2025_2025_11.zip", quiet = TRUE),
    "Conflicting `issue_year`.*2026.*2025"
  )
  expect_identical(data[[1L]]$issue_year, 2026L)
})

test_that("FlatGeobuf member metadata fills gaps and reports conflicting years", {
  layer <- data.frame(
    polygon_uuid = c("recorded", "inferred"), issue_year = c(2026L, NA_integer_),
    rcom_year = c(2025L, NA_integer_)
  )
  layers <- list("MB0001_2026_2025_38" = layer)
  expect_warning(
    result <- normalize_fude_layers(layers, archive_name = "MB0001_2024_2025_38"),
    "Conflicting `issue_year`.*2026.*2024"
  )
  expect_identical(result[[1L]]$issue_year, c(2026L, 2026L))
  expect_warning(
    result <- normalize_fude_layers(layers, archive_name = "my-copy", rcom_year = 2020L),
    "Conflicting `rcom_year`.*2025.*2020"
  )
  expect_identical(result[[1L]]$rcom_year, c(2025L, 2020L))
})

test_that("ls_fude() derives municipality codes without inferring years", {
  layer <- data.frame(polygon_uuid = c("a", "b"), key = "3820102001")
  summary <- ls_fude(list("MB0001_2026_2025_38" = layer))
  expect_identical(summary$name, "MB0001_2026_2025_38")
  expect_identical(summary$issue_year, NA_integer_)
  expect_identical(summary$rcom_year, NA_integer_)
  expect_identical(summary$local_government_cd, "382019")
  expect_identical(summary$pref_romaji, "Ehime")
  expect_identical(summary$n_polygons, 2L)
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

  expect_named(result, c(
    "name", "n_polygons", "local_government_cd", "pref_name", "pref_romaji",
    "city_name", "city_romaji", "issue_year", "rcom_year"
  ))
  expect_identical(result$pref_romaji, rep("Ehime", 3L))
  expect_identical(result$rcom_year, c(2020L, 2025L, NA_integer_))
  expect_identical(result$n_polygons, c(1L, 2L, 1L))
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

  result <- suppressMessages(combine_fude(list(prior, keyed, old), list(b), city, issue_year = 2022L))
  expect_setequal(result$fude$polygon_uuid, c("legacy", "keyed"))
  expect_identical(result$fude$issue_year, c(2022L, 2022L))
  expect_identical(result$fude_split$polygon_uuid, "legacy")
  expect_identical(result$fude_split$key, b$key)
  expect_equal(as.numeric(sf::st_area(result$fude_split)), 2)
  split_centroid <- sf::st_sfc(sf::st_point(c(1.5, 1)), crs = 3857)
  lonlat <- sf::st_coordinates(sf::st_transform(split_centroid, "OGC:CRS84"))
  expect_true(sf::st_crs(result$fude_split$centroid) == sf::st_crs(result$fude_split))
  expect_equal(sf::st_coordinates(result$fude_split$centroid), sf::st_coordinates(split_centroid))
  expect_equal(result$fude_split$point_lng, unname(lonlat[1L, "X"]))
  expect_equal(result$fude_split$point_lat, unname(lonlat[1L, "Y"]))

  expect_error(combine_fude(old, list(b), city, issue_year = 2021L), "issue year 2021")
  expect_error(combine_fude(keyed, list(b), city, issue_year = 2021L), "issue year 2021")
  expect_error(combine_fude(keyed, list(b), city, year = 2022L), "unused argument")
  expect_error(
    combine_fude(keyed, list(b), city, issue_year = c(2021L, 2022L)),
    "`issue_year` must be a single issue year"
  )

  prior_legacy <- old
  prior_legacy$issue_year <- 2021L
  expect_error(
    suppressMessages(combine_fude(list(old, prior_legacy), list(b), city)),
    "Specify `issue_year`.*multiple issue years"
  )

  outside <- old
  sf::st_geometry(outside) <- square(5, 6)
  empty <- suppressMessages(combine_fude(outside, list(b), city, issue_year = 2022L))
  expect_equal(nrow(empty$fude), 0L)
  expect_equal(nrow(empty$fude_split), 0L)
})
