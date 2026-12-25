test_that("read_fude() reads land improvement project polygons alongside Fude polygons", {
  skip_if(Sys.which("zip") == "", "zip command is required to create the archive fixture")
  skip_if_not(any(sf::st_drivers()$name == "FlatGeobuf" & sf::st_drivers()$write))

  input_dir <- tempfile()
  dir.create(input_dir)
  old_directory <- setwd(input_dir)
  on.exit({
    setwd(old_directory)
    unlink(input_dir, recursive = TRUE)
  }, add = TRUE)

  national <- "MC0001_2024_2025_01.fgb"
  prefectural <- "mc0002_2024_2025_01.fgb"
  parcel <- "MB0001_2026_2025_01.fgb"
  ring <- rbind(c(141, 43), c(141.01, 43), c(141.01, 43.01), c(141, 43.01), c(141, 43))
  geom <- sf::st_sfc(sf::st_polygon(list(ring)), crs = 4326)
  project <- sf::st_sf(uuid = "district-part", KEY = "0145600035", AREA = 15, N_TIKU_CODE = "0123", geometry = geom)
  sf::st_write(project, national, quiet = TRUE)
  names(project)[names(project) == "N_TIKU_CODE"] <- "P_TIKU_CODE"
  sf::st_write(project, prefectural, quiet = TRUE)
  sf::st_write(sf::st_sf(polygon_uuid = "parcel", land_type = 100L, geometry = geom), parcel, quiet = TRUE)
  utils::zip("my-copy.zip", c(national, prefectural, parcel), flags = "-q")

  result <- read_fude("my-copy.zip", quiet = TRUE, supplementary = TRUE, crs = 3857)
  for (type in c("national", "prefectural")) {
    member <- if (type == "national") national else prefectural
    layer <- result[[tools::file_path_sans_ext(member)]]
    expect_s3_class(layer, "sf")
    expect_identical(layer$uuid, "district-part")
    expect_identical(layer$key, "0145600035")
    district_code <- if (type == "national") "n_tiku_code" else "p_tiku_code"
    expect_identical(layer[[district_code]], "0123")
    expect_identical(layer$local_government_cd, "014567")
    expect_identical(layer$data_year, 2024L)
    expect_match(cite_fude(layer)$en, paste(type, "projects"), fixed = TRUE)
    expect_identical(layer$rcom_year, 2025L)
    expect_false(any(c("KEY", "issue_year", "polygon_uuid", "project_type") %in% names(layer)))
    expect_equal(layer$area, 15)
    expect_s3_class(layer$geometry_area, "units")
    expect_equal(layer$a, as.numeric(units::set_units(layer$geometry_area, "a")))
    expect_identical(sf::st_crs(layer)$epsg, 3857L)
  }
  expect_identical(result$MB0001_2026_2025_01$issue_year, 2026L)
  expect_false("project_type" %in% names(result$MB0001_2026_2025_01))
  expect_true(is.factor(result$MB0001_2026_2025_01$land_type_jp))

  file.copy(national, "districts.fgb")
  utils::zip("MC0001_2024_2025_01.zip", "districts.fgb", flags = "-q")
  from_archive <- read_fude("MC0001_2024_2025_01.zip", quiet = TRUE)$districts
  expect_identical(from_archive$data_year, 2024L)
  expect_match(cite_fude(from_archive)$en, "national projects", fixed = TRUE)
  expect_identical(from_archive$rcom_year, 2025L)
  expect_false(any(c("geometry_area", "project_type") %in% names(from_archive)))
  expect_identical(read_fude(pref = 1L, project_type = "national", quiet = TRUE)$districts, from_archive)

  utils::zip("MC0002_2024_2025_01.zip", prefectural, flags = "-q")
  downloaded <- read_fude(pref = "01", project_type = "prefectural", quiet = TRUE)
  expect_named(downloaded, "mc0002_2024_2025_01")
  expect_identical(downloaded[[1L]]$data_year, 2024L)
  expect_false("project_type" %in% names(downloaded[[1L]]))
  expect_match(cite_fude(downloaded[[1L]])$en, "prefectural projects", fixed = TRUE)

  utils::zip("unidentified.zip", "districts.fgb", flags = "-q")
  expect_error(read_fude("unidentified.zip", quiet = TRUE), "polygon_uuid")
})

test_that("ls_fude() lists project polygons by recorded data year and municipality", {
  project <- data.frame(
    uuid = c("a", "b", "c"), data_year = c(2023L, 2024L, NA_integer_),
    rcom_year = 2025L, key = "3820701019", local_government_cd = c("382078", "382078", NA)
  )
  layers <- list(MC0001_2024_2025_38 = project)
  listed <- ls_fude(layers)

  expect_identical(listed$data_year, c(2023L, 2024L, NA_integer_))
  expect_identical(listed$rcom_year, rep(2025L, 3L))
  expect_identical(listed$local_government_cd, rep("382078", 3L))
  expect_identical(listed$n_polygons, rep(1L, 3L))
  expect_named(listed, c(
    "name", "n_polygons", "local_government_cd", "pref_name", "pref_romaji",
    "city_name", "city_romaji", "data_year", "rcom_year"
  ))
  expect_identical(listed$pref_romaji, rep("Ehime", 3L))

  layers$MB0001_2026_2025_38 <- data.frame(
    polygon_uuid = c("parcel-a", "parcel-b"), issue_year = 2026L,
    rcom_year = 2025L, local_government_cd = "382078"
  )
  mixed <- ls_fude(layers)
  expect_named(mixed, append(names(listed), "issue_year", after = 7L))
  expect_identical(mixed$n_polygons, c(2L, 1L, 1L, 1L))
  expect_identical(mixed$issue_year, c(2026L, rep(NA_integer_, 3L)))
  expect_identical(mixed$data_year, c(NA_integer_, 2023L, 2024L, NA_integer_))
})

test_that("directly read project layers use their columns and optional source filenames", {
  ring <- rbind(c(132, 33), c(133, 33), c(133, 34), c(132, 34), c(132, 33))
  polygon <- sf::st_polygon(list(ring))
  raw <- sf::st_sf(
    uuid = c("a", "b"), KEY = c("3820701019", "3820102001"), N_TIKU_CODE = "12345678",
    CITY_NAME = c("Ozu", "Matsuyama"), KCITY_NAME = c("Former Ozu", "Former Matsuyama"),
    RCOM_NAME = c("Name from the file", "Mitarai"),
    geometry = sf::st_sfc(polygon, polygon, crs = 4326)
  )
  source <- list("MC0001_2024_2025_38.fgb" = raw)

  listed <- ls_fude(raw)
  expect_identical(listed$local_government_cd, c("382019", "382078"))
  expect_identical(listed$data_year, rep(NA_integer_, 2L))
  expect_match(cite_fude(raw)$en, "Land Improvement Project Polygon Data (national projects)", fixed = TRUE)
  expect_match(cite_fude(source)$en, "source data year 2024, agricultural community reference year 2025", fixed = TRUE)

  selected <- extract_fude(raw, city = "Ozu", rcom = "^Name from the file$")
  expect_identical(selected$uuid, "a")
  expect_identical(extract_fude(raw, city = "Ozu")$uuid, "a")
  expect_false("project_type" %in% names(selected))
  expect_identical(cite_fude(selected), cite_fude(raw))
  expect_identical(nrow(extract_fude(source, data_year = 2024)), 2L)

  summary <- summarise_fude(raw, format = "table")
  expect_identical(summary$rcom_name, c("Mitarai", "Name from the file"))
  dated_summary <- summarise_fude(source, format = "table")
  expect_identical(dated_summary$data_year, rep(2024L, 2L))
  expect_identical(dated_summary$rcom_year, rep(2025L, 2L))
})

test_that("extract_fude() filters project polygons by data year and community reference year", {
  point <- sf::st_point(c(132, 33))
  older <- sf::st_sf(
    uuid = "2020-reference", KEY = "3820701019", data_year = 2023L,
    rcom_year = 2020L, geometry = sf::st_sfc(point, crs = 4326)
  )
  recent <- sf::st_sf(
    uuid = c("2025-reference", "missing-key"), key = c("3820701019", NA),
    local_government_cd = "382078", geometry = sf::st_sfc(point, point, crs = 4326)
  )
  layers <- list(MC0001_2023_2020_38 = older, MC0001_2024_2025_38 = recent)
  city <- "\u5927\u6D32\u5E02"

  result <- extract_fude(layers, city = city, rcom = "^\u67DA\u6728\u753A$", data_year = 2023)
  expect_s3_class(result, "sf")
  expect_identical(result$uuid, "2020-reference")
  expect_identical(result$data_year, 2023L)
  expect_identical(result$rcom_year, 2020L)

  expect_warning(
    result <- extract_fude(layers, city = city, rcom = "^\u67DA\u6728$", data_year = 2024),
    "polygons without community keys.*only by municipality"
  )
  expect_identical(result$uuid, c("2025-reference", "missing-key"))
  expect_identical(result$data_year, rep(2024L, 2L))
  expect_identical(result$rcom_year, rep(2025L, 2L))
  expect_false("issue_year" %in% names(result))
  expect_equal(nrow(extract_fude(layers, data_year = 2022)), 0L)

  expect_error(extract_fude(recent, issue_year = 2024), "Use `data_year`")
  parcels <- sf::st_sf(polygon_uuid = "parcel", geometry = sf::st_sfc(point, crs = 4326))
  expect_error(extract_fude(parcels, data_year = 2024), "Use `issue_year`")
  expect_error(extract_fude(list(older, parcels)), "each call")
})
