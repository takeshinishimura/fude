fude_summary_rectangle <- function(left, right, bottom = 0, top = 10) {
  ring <- cbind(c(left, right, right, left, left), c(bottom, bottom, top, top, bottom))
  sf::st_polygon(list(ring))
}

test_that("summarise_fude() reports land improvement polygons by region and data year", {
  rectangle <- fude_summary_rectangle
  projects <- sf::st_sf(
    uuid = c("a", "b", "a"), key = "3820701019", data_year = c(2024L, 2024L, 2025L),
    rcom_reference_year = 2025L, n_tiku_code = "12345678", area = 1,
    geometry = sf::st_sfc(rectangle(0, 10), rectangle(0, 30), rectangle(0, 10), crs = 6933)
  )
  layers <- list(MC0001_2024_2025_38 = projects[1:2, ], MC0001_2025_2025_38 = projects[3, ])
  result <- summarise_fude(layers, format = "table")
  expect_identical(result, summarise_fude(projects, format = "table"))
  expect_identical(result$rcom_name, rep("\u67DA\u6728", 2L))
  expect_identical(result$data_year, c(2024L, 2025L))
  expect_identical(result$rcom_reference_year, rep(2025L, 2L))
  expect_identical(result$n_polygons, c(2L, 1L))
  expect_equal(result$total_area_ha, c(0.04, 0.01))
  expect_equal(result$median_polygon_area_a, c(2, 1))
  expect_false("issue_year" %in% names(result))

  tree <- capture.output(summarise_fude(projects, level = "city", ascii = TRUE, name_style = "romaji"))
  expect_identical(tree[c(1L, 4L)], paste0(
    "Land improvement project polygons (data_year = ", c(2024, 2025), ", rcom_reference_year = 2025)"
  ))
  expect_match(tree[3L], "(2 polygons, 0.04 ha) / 1", fixed = TRUE)
  expect_match(tree[6L], "(1 polygon, 0.01 ha) / 1", fixed = TRUE)

  expect_error(summarise_fude(projects[c(1L, 1L), ]), "unique `uuid`")
  parcels <- projects[1L, ]
  parcels$polygon_uuid <- parcels$uuid
  expect_error(summarise_fude(list(projects, parcels)), "each call")
})

test_that("summarise_fude() allocates split areas and counts original polygons once", {
  rectangle <- fude_summary_rectangle
  boundary <- sf::st_sf(
    key = c("3820701001", "3820702002", "3820702003"), rcom_reference_year = 2020L,
    pref_name = "Ehime", city_name = "Ozu", kcity_name = c("First", "Second", "Second"),
    rcom_name = c("West", "East", "Unused"),
    geometry = sf::st_sfc(rectangle(0, 60), rectangle(60, 100), rectangle(100, 150), crs = 6933)
  )
  parcels <- sf::st_sf(
    polygon_uuid = "crossing", local_government_cd = "382078", issue_year = 2022L,
    land_type = 100L, geometry = sf::st_sfc(rectangle(0, 100), crs = 6933)
  )

  combined <- suppressMessages(combine_fude(parcels, boundary, city = NULL))
  result <- summarise_fude(combined, format = "table", by_land_type = TRUE)
  expect_identical(result$key, boundary$key[1:2])
  expect_identical(result$rcom_name, c("West", "East"))
  expect_identical(result$rcom_reference_year, c(2020L, 2020L))
  expect_identical(result$boundary_rcom_reference_year, c(2020L, 2020L))
  expect_identical(result$land_type, c(100L, 100L))
  expect_identical(result$count, c(0L, 0L))
  expect_identical(result$n_polygons, c(1L, 0L))
  expect_equal(result$total_area_ha, c(0.06, 0.04))
  expect_equal(result$median_polygon_area_a, c(10, NA_real_))

  former <- summarise_fude(combined, format = "table", level = "kcity")
  expect_identical(former$key, c("3820701000", "3820702000"))
  expect_identical(former$count, c(1L, 1L))
  expect_equal(former$total_area_ha, c(0.06, 0.04))

  city <- summarise_fude(combined, format = "table", level = "city")
  expect_identical(city$key, "3820700000")
  expect_identical(city$count, 2L)
  expect_identical(city$n_polygons, 1L)
  expect_equal(city$total_area_ha, 0.10)
  expect_equal(city$median_polygon_area_a, 10)

  pref <- summarise_fude(combined, format = "table", level = "pref")
  expect_identical(pref$key, "3800000000")
  expect_identical(pref$pref, "38")
  expect_equal(pref$total_area_ha, 0.10)

  expect_output(
    tree <- summarise_fude(combined, ascii = TRUE),
    "Fude Polygons", fixed = TRUE
  )
  expect_identical(tree[1L], "Fude Polygons (issue_year = 2022, rcom_reference_year = 2020)")
  expect_true("`- Ehime [38] (1 polygon, 0.1 ha) / 1" %in% tree)
  expect_true("    `- Ozu [38207] (1 polygon, 0.1 ha) / 2" %in% tree)
  expect_true("        |   `- West [3820701001] (1 polygon, 0.06 ha)" %in% tree)
  expect_true("            `- East [3820702002] (0 polygons, 0.04 ha)" %in% tree)

  preview <- capture.output(summarise_fude(
    combined, ascii = TRUE, show_year = FALSE, show_key = FALSE, show_count = FALSE
  ))
  expect_identical(preview[1:2], c("Fude Polygons", "`- Ehime (1 polygon, 0.1 ha)"))
  city_preview <- capture.output(summarise_fude(
    combined, level = "city", ascii = TRUE, show_year = FALSE
  ))
  expect_identical(city_preview, c(
    "Fude Polygons", "`- Ehime [38] (1 polygon, 0.1 ha) / 1",
    paste0("    `- Ozu [38207] (1 polygon, 0.1 ha) / ", city$count)
  ))
})

test_that("summarise_fude() groups keyed polygons by issue year and optional land type", {
  rectangle <- fude_summary_rectangle
  boundary <- sf::st_sf(
    key = "3820701019", rcom_reference_year = 2025L, rcom_name = "Yunoki",
    geometry = sf::st_sfc(rectangle(0, 20), crs = 6933)
  )
  parcels <- sf::st_sf(
    polygon_uuid = c("a", "a", "b", "c"), key = boundary$key,
    issue_year = c(2025L, 2026L, 2026L, 2026L), rcom_reference_year = c(2020L, 2025L, 2025L, 2025L),
    land_type = c(100L, 200L, 200L, NA_integer_),
    geometry = sf::st_sfc(rectangle(0, 10), rectangle(0, 10), rectangle(10, 40), rectangle(40, 90), crs = 6933)
  )
  expect_warning(
    combined <- suppressMessages(combine_fude(parcels, boundary, city = NULL)),
    "reference years differ"
  )

  result <- summarise_fude(combined, format = "table")
  expect_identical(result$issue_year, c(2025L, 2026L))
  expect_identical(result$rcom_reference_year, c(2020L, 2025L))
  expect_identical(result$boundary_rcom_reference_year, c(2025L, 2025L))
  expect_identical(result$rcom_name, rep("Yunoki", 2L))
  expect_identical(result$n_polygons, c(1L, 3L))
  expect_equal(result$total_area_ha, c(0.01, 0.09))
  expect_equal(result$median_polygon_area_a, c(1, 3))

  standalone <- summarise_fude(combined$fude, format = "table")
  expect_identical(standalone$rcom_reference_year, c(2020L, 2025L))
  expect_identical(standalone$rcom_name, c("\u67DA\u6728\u753A", "\u67DA\u6728"))
  expect_false("boundary_rcom_reference_year" %in% names(standalone))
  heading <- capture.output(summarise_fude(combined, level = "pref", max_lines = 1L))[1L]
  expect_identical(heading, "Fude Polygons (issue_year = 2025, rcom_reference_year = 2020 [fude], 2025 [boundary])")

  by_type <- summarise_fude(combined, format = "table", by_land_type = TRUE)
  expect_identical(by_type$land_type, c(100L, 200L, NA_integer_))
  expect_equal(by_type$total_area_ha, c(0.01, 0.04, 0.05))
  expect_equal(by_type$median_polygon_area_a, c(1, 2, 5))

  by_type_city <- summarise_fude(combined, format = "table", level = "city", by_land_type = TRUE)
  expect_identical(by_type_city$count, c(1L, 1L, 1L))

  combined$fude <- combined$fude[combined$fude$issue_year == 2026L, ]
  combined$rcom$rcom_reference_year <- 2020L
  heading <- capture.output(summarise_fude(combined, level = "pref", max_lines = 1L))[1L]
  expect_identical(heading, "Fude Polygons (issue_year = 2026, rcom_reference_year = 2025 [fude], 2020 [boundary])")
})

test_that("summarise_fude() avoids double-counting when keyed and split polygons are mixed", {
  rectangle <- fude_summary_rectangle
  boundary <- sf::st_sf(
    key = c("3820701001", "3820701002"),
    geometry = sf::st_sfc(rectangle(0, 60), rectangle(60, 100), crs = 6933)
  )
  parcels <- sf::st_sf(
    polygon_uuid = c("legacy", "keyed"), key = c(NA, boundary$key[2L]),
    local_government_cd = "382078", issue_year = 2022L,
    geometry = sf::st_sfc(rectangle(0, 100), rectangle(60, 90, 10, 20), crs = 6933)
  )
  combined <- suppressMessages(combine_fude(parcels, boundary, city = NULL))
  result <- summarise_fude(combined, format = "table")
  expect_identical(result$n_polygons, c(1L, 1L))
  expect_equal(result$total_area_ha, c(0.06, 0.07))
  expect_equal(result$median_polygon_area_a, c(10, 3))
  expect_identical(result$rcom_reference_year, c(NA_integer_, NA_integer_))
  expect_error(summarise_fude(combined, by_land_type = TRUE), "land_type")

  combined$fude <- rbind(combined$fude, combined$fude[1L, ])
  expect_error(summarise_fude(combined), "unique `polygon_uuid`")
})

test_that("summarise_fude() resolves names for keyed layers by reference year", {
  rectangle <- fude_summary_rectangle
  old <- sf::st_sf(
    polygon_uuid = "a", KEY = " 3820701019 ", land_type = 100L,
    geometry = sf::st_sfc(rectangle(0, 10), crs = 6933)
  )
  modern <- sf::st_sf(
    polygon_uuid = "a", key = 3820701019, land_type = 200L,
    geometry = sf::st_sfc(rectangle(0, 20), crs = 6933)
  )
  data <- list(MB0001_2026_2020_38 = old, MB0001_2026_2025_38 = modern)

  result <- summarise_fude(data, format = "table", by_land_type = TRUE)
  expect_identical(result$key, rep("3820701019", 2L))
  expect_identical(result$issue_year, rep(2026L, 2L))
  expect_identical(result$rcom_reference_year, c(2020L, 2025L))
  expect_identical(result$rcom_name, c("\u67DA\u6728\u753A", "\u67DA\u6728"))
  expect_identical(result$land_type, c(100L, 200L))
  expect_equal(result$total_area_ha, c(0.01, 0.02))

  former <- summarise_fude(data, format = "table", level = "kcity")
  expect_identical(former$key, rep("3820701000", 2L))
  expect_identical(former$kcity_name, rep("\u5927\u6D32\u753A", 2L))
  city <- summarise_fude(data, format = "table", level = "city")
  expect_identical(city$key, rep("3820700000", 2L))
  expect_identical(city$city_name, rep("\u5927\u6D32\u5E02", 2L))
  pref <- summarise_fude(data, format = "table", level = "pref")
  expect_identical(pref$key, rep("3800000000", 2L))
  expect_identical(pref$pref_name, rep("\u611B\u5A9B\u770C", 2L))

  unknown <- summarise_fude(modern, format = "table")
  expect_identical(unknown$rcom_reference_year, NA_integer_)
  expect_identical(unknown$rcom_name, NA_character_)
  expect_equal(unknown$total_area_ha, 0.02)
})

test_that("summarise_fude() requires a valid key for every unjoined polygon", {
  legacy <- read_fude(system.file("extdata", "castle.zip", package = "fude"), quiet = TRUE)
  expect_error(summarise_fude(legacy), "Every polygon needs.*combine_fude")

  parcel <- legacy[[1L]]
  parcel$key <- " \t"
  expect_error(summarise_fude(parcel, level = "city"), "Every polygon needs.*combine_fude")
  parcel$key <- "123"
  expect_error(summarise_fude(parcel), "ten-character region `key`")
})

test_that("summarise_fude() displays or selects name styles for both input types", {
  parcel <- sf::st_sf(
    polygon_uuid = "a", key = "3820701019", issue_year = 2026L, rcom_reference_year = 2025L,
    geometry = sf::st_sfc(fude_summary_rectangle(0, 10), crs = 6933)
  )
  name_columns <- c(
    "pref_name", "pref_kana", "pref_romaji", "city_name", "city_kana", "city_romaji",
    "kcity_name", "rcom_name", "rcom_kana", "rcom_romaji"
  )
  raw <- summarise_fude(parcel, format = "table")
  expect_identical(intersect(names(raw), name_columns), name_columns)
  expect_true(all(!is.na(raw[name_columns])))

  boundary <- cbind(parcel[c("key", "rcom_reference_year")], as.data.frame(raw[name_columns]))
  boundary$city_romaji <- factor("Ozu")
  combined <- suppressMessages(combine_fude(parcel, boundary, city = NULL))
  joined <- summarise_fude(combined, format = "table")
  expect_identical(intersect(names(joined), name_columns), name_columns)
  expect_identical(joined$city_romaji, "Ozu")

  for (data in list(parcel, combined)) {
    all_names <- summarise_fude(data, format = "table")
    kanji <- summarise_fude(data, format = "table", name_style = "kanji")
    expect_identical(kanji, all_names[setdiff(names(all_names), grep("_(kana|romaji)$", name_columns, value = TRUE))])
    kana <- summarise_fude(data, format = "table", name_style = "kana")
    expect_identical(intersect(names(kana), name_columns), c("pref_kana", "city_kana", "kcity_name", "rcom_kana"))
    romaji <- summarise_fude(data, format = "table", name_style = "romaji")
    expect_identical(intersect(names(romaji), name_columns), c("pref_romaji", "city_romaji", "kcity_name", "rcom_romaji"))
    expect_identical(romaji$kcity_name, all_names$kcity_name)
    both <- summarise_fude(data, format = "table", name_style = c("kana", "romaji"))
    expect_identical(intersect(names(both), name_columns), name_columns[c(2, 3, 5, 6, 7, 9, 10)])
    expect_equal(both$total_area_ha, all_names$total_area_ha)
  }

  pref <- summarise_fude(parcel, format = "table", level = "pref", name_style = "romaji")
  expect_identical(pref$pref_romaji, raw$pref_romaji)
  expect_identical(intersect(names(pref), name_columns), "pref_romaji")
})

test_that("summarise_fude() separates trees by year and land type and can write the full output", {
  polygon <- fude_summary_rectangle(0, 10)
  data <- sf::st_sf(
    polygon_uuid = c("a", "a", "b"), key = "3820701019",
    issue_year = c(2025L, 2026L, 2026L), rcom_reference_year = c(2020L, 2025L, 2025L),
    land_type = c(100L, 200L, NA_integer_),
    geometry = sf::st_sfc(polygon, polygon, polygon, crs = 6933)
  )
  file <- tempfile(fileext = ".txt")
  on.exit(unlink(file), add = TRUE)

  written <- withVisible(summarise_fude(
    data, format = "tree", level = "city", name_style = "kanji", by_land_type = TRUE,
    file = file, max_lines = 1L
  ))
  lines <- written$value
  expect_false(written$visible)
  expect_identical(readLines(file, encoding = "UTF-8"), lines)
  expect_length(lines, 9L)
  expect_identical(lines[c(1L, 4L, 7L)], c(
    "Fude Polygons (issue_year = 2025, rcom_reference_year = 2020, land_type = 100)",
    "Fude Polygons (issue_year = 2026, rcom_reference_year = 2025, land_type = 200)",
    "Fude Polygons (issue_year = 2026, rcom_reference_year = 2025, land_type = unknown)"
  ))
  expect_true(all(grepl("\u5927\u6D32\u5E02", lines[c(3L, 6L, 9L)], fixed = TRUE)))

  displayed <- capture.output(result <- summarise_fude(
    data, format = "tree", level = "city", name_style = "kanji", by_land_type = TRUE, max_lines = 1L
  ))
  expect_identical(displayed, c(lines[1L], "... (8 lines omitted)"))
  expect_identical(result, lines)

  hidden_years <- capture.output(summarise_fude(
    data[2:3, ], level = "pref", by_land_type = TRUE, show_year = FALSE
  ))
  expect_identical(hidden_years[c(1L, 3L)], c(
    "Fude Polygons (land_type = 200)", "Fude Polygons (land_type = unknown)"
  ))
  varying_years <- capture.output(summarise_fude(
    data, level = "pref", show_year = FALSE, show_key = FALSE, show_count = FALSE
  ))
  expect_identical(varying_years[1L], "Fude Polygons (issue_year = 2025, rcom_reference_year = 2020)")
})
