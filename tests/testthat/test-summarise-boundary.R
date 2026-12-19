capture_boundary_summary <- function(...) {
  utils::capture.output(summarise_boundary(format = "tree", ...))
}

test_that("summarise_boundary() counts distinct child regions within each pair of years", {
  boundary <- data.frame(
    key = c("3820102001", "3820102001", "3820102002", "3820200000"),
    pref_name = "Ehime", city_name = c(rep("Matsuyama", 3L), "Imabari"),
    kcity_name = c(rep("Gogoshima", 3L), NA_character_),
    rcom_name = c(rep("Tomari", 3L), NA_character_),
    rcom_romaji = c(rep("Tomari", 3L), NA_character_),
    rcom_reference_year = 2025L, boundary_year = 2025L
  )
  updated <- boundary[1L, ]
  updated$boundary_year <- "2026"
  prior <- boundary[1L, ]
  prior$rcom_reference_year <- prior$boundary_year <- 2020L
  prior$rcom_name <- "Previous name"

  result <- summarise_boundary(list(prior, boundary, updated), format = "table")
  expect_s3_class(result, "tbl_df")
  expect_identical(names(result)[1:2], c("level", "key"))
  table_2025 <- result[result$rcom_reference_year == "2025" & result$boundary_year == "2025", ]
  expect_identical(table_2025$level, c("pref", "city", "city", "kcity", "rcom", "rcom"))
  expect_identical(table_2025$key, c("38", "38201", "38202", "3820102", "3820102001", "3820102002"))
  expect_identical(table_2025$count, c(2L, 1L, 0L, 2L, 0L, 0L))
  expect_identical(result$boundary_year[result$key == "3820102001"], c("2020", "2025", "2026"))
  expect_identical(result$name[result$key == "3820102001"], c("Previous name", "Tomari", "Tomari"))

  romaji <- summarise_boundary(boundary, format = "table", name_style = "romaji")
  expect_false("kana" %in% names(romaji))
  expect_identical(romaji$name, table_2025$name)
  expect_identical(romaji$romaji[romaji$level == "rcom"], c("Tomari", "Tomari"))

  kana <- summarise_boundary(boundary, format = "table", name_style = "kana")
  expect_identical(kana$name, table_2025$name)
  expect_false("romaji" %in% names(kana))

  for (level in unique(table_2025$level)) {
    expect_identical(
      summarise_boundary(boundary, format = "table", level = level),
      table_2025[table_2025$level == level, ]
    )
  }
  expect_identical(
    capture_boundary_summary(boundary, level = "city", ascii = TRUE, show_year = FALSE),
    c("Agricultural community boundaries", "`- Ehime [38] / 2", "    |- Matsuyama [38201] / 1",
      "    `- Imabari [38202]")
  )
})

test_that("summarise_boundary() returns typed tables for keyless and empty inputs", {
  prefectures <- data.frame(pref_name = c("Ehime", "Ehime", "Kochi"))
  result <- summarise_boundary(prefectures, format = "table")
  expect_identical(result$name, c("Ehime", "Kochi"))
  expect_identical(result$key, rep(NA_character_, 2L))
  expect_identical(result$count, c(0L, 0L))
  expect_identical(result$boundary_year, rep(NA_character_, 2L))
  expect_identical(summarise_boundary(list(), format = "table"), result[FALSE, , drop = FALSE])
})

test_that("summarise_boundary() defaults to a tree with counts and distinct regions", {
  boundary <- data.frame(
    key = c("3820102002", "3820102001", "3820102001"),
    pref_name = "\u611b\u5a9b\u770c",
    city_name = "\u677e\u5c71\u5e02",
    kcity_name = "\u8208\u5c45\u5cf6\u6751",
    rcom_name = "\u6cca",
    rcom_kana = "\u3068\u307e\u308a",
    rcom_romaji = "Tomari",
    rcom_reference_year = 2025L,
    boundary_year = 2026L
  )

  expect_identical(
    utils::capture.output(summarise_boundary(boundary)),
    c(
      "Agricultural community boundaries (boundary_year = 2026, rcom_reference_year = 2025)",
      "\u2514\u2500 \u611b\u5a9b\u770c [38] / 1",
      "    \u2514\u2500 \u677e\u5c71\u5e02 [38201] / 1",
      "        \u2514\u2500 \u8208\u5c45\u5cf6\u6751 [3820102] / 2",
      "            \u251c\u2500 \u6cca \u3068\u307e\u308a Tomari [3820102001]",
      "            \u2514\u2500 \u6cca \u3068\u307e\u308a Tomari [3820102002]"
    )
  )
})

test_that("summarise_boundary(format = \"tree\") handles lists with different reference years and CRSs", {
  old <- sf::st_sf(
    key = "3820701019", pref_name = "Ehime", city_name = "Ozu",
    kcity_name = "Ozu", rcom_name = "Yunoki-machi", rcom_reference_year = 2020L,
    boundary_year = 2020L,
    geometry = sf::st_sfc(sf::st_point(c(0, 0)), crs = 4326)
  )
  recent <- sf::st_transform(old, 3857)
  recent$rcom_name <- "Yunoki"
  recent$rcom_reference_year <- "2025"
  recent$boundary_year <- "2025"

  lines <- capture_boundary_summary(
    list(old, recent), show_year = FALSE, show_key = FALSE, show_count = FALSE, ascii = TRUE
  )
  expect_identical(
    lines[c(1L, 5L, 6L, 10L)],
    c(
      "Agricultural community boundaries (rcom_reference_year = 2020)",
      "            `- Yunoki-machi",
      "Agricultural community boundaries (rcom_reference_year = 2025)",
      "            `- Yunoki"
    )
  )
  expect_identical(
    capture_boundary_summary(old, show_year = FALSE, show_count = FALSE)[1L],
    "Agricultural community boundaries"
  )
  expect_identical(
    capture_boundary_summary(list(old, recent), show_year = TRUE, show_count = FALSE)[c(1L, 6L)],
    c(
      "Agricultural community boundaries (boundary_year = 2020, rcom_reference_year = 2020)",
      "Agricultural community boundaries (boundary_year = 2025, rcom_reference_year = 2025)"
    )
  )

  updated <- recent
  updated$boundary_year <- 2026L
  expect_identical(
    capture_boundary_summary(list(recent, updated), show_year = TRUE, show_count = FALSE)[1L],
    "Agricultural community boundaries (boundary_year = 2025, 2026, rcom_reference_year = 2025)"
  )
})

test_that("summarise_boundary(format = \"tree\") stops at the boundary level and labels unnamed regions by code", {
  boundary <- data.frame(
    key = c("3820100000", "3820201000", "3820499999"),
    pref_name = "Ehime",
    city_name = c("Matsuyama", "Imabari", "Yawatahama"),
    kcity_name = c(NA, "Imabari", NA),
    rcom_name = NA_character_
  )

  expect_identical(
    capture_boundary_summary(
      boundary, show_year = FALSE, show_key = FALSE, show_count = FALSE, ascii = TRUE
    ),
    c(
      "Agricultural community boundaries",
      "`- Ehime",
      "    |- Matsuyama",
      "    |- Imabari",
      "    |   `- Imabari",
      "    `- Yawatahama",
      "        `- [3820499]",
      "            `- [3820499999]"
    )
  )
  expect_identical(capture_boundary_summary(boundary[FALSE, ]), character())
  expect_identical(
    capture_boundary_summary(boundary, show_year = TRUE, show_count = FALSE)[1L],
    "Agricultural community boundaries (boundary_year = unknown, rcom_reference_year = unknown)"
  )
  expect_error(summarise_boundary(format = "tree", boundary["key"]), "Missing boundary columns")
})

test_that("summarise_boundary(format = \"tree\") skips levels whose name columns are absent", {
  boundary <- data.frame(
    key = c("3820102001", "3820102002"),
    pref_name = "Ehime",
    city_name = "Matsuyama",
    rcom_name = c("Mitonodai", "Tomari")
  )
  tree <- c(
    "Agricultural community boundaries",
    "`- Ehime",
    "    `- Matsuyama"
  )

  expect_identical(
    capture_boundary_summary(
      boundary[c("key", "pref_name", "city_name")],
      show_year = FALSE, show_key = FALSE, show_count = FALSE, ascii = TRUE
    ),
    tree
  )
  expect_identical(
    capture_boundary_summary(
      boundary, show_year = FALSE, show_key = FALSE, show_count = FALSE, ascii = TRUE
    ),
    c(tree, "        |- Mitonodai", "        `- Tomari")
  )

  boundary$kcity_name <- "Gogoshima"
  boundary$rcom_name <- NULL
  expect_identical(
    capture_boundary_summary(
      boundary, show_year = FALSE, show_key = FALSE, show_count = FALSE, ascii = TRUE
    ),
    c(tree, "        `- Gogoshima")
  )

  boundary$rcom_romaji <- c("Mitonodai", "Tomari")
  expect_identical(
    capture_boundary_summary(
      boundary, show_year = FALSE, show_key = FALSE, show_count = FALSE, ascii = TRUE
    ),
    c(
      tree,
      "        `- Gogoshima",
      "            |- Mitonodai",
      "            `- Tomari"
    )
  )
  expect_identical(
    capture_boundary_summary(
      boundary, name_style = "kanji", show_year = FALSE,
      show_key = FALSE, show_count = FALSE, ascii = TRUE
    ),
    c(tree, "        `- Gogoshima", "            |- [3820102001]", "            `- [3820102002]")
  )
})

test_that("summarise_boundary(format = \"tree\") displays the selected name styles", {
  boundary <- data.frame(
    key = "3820102001",
    pref_name = "\u611b\u5a9b\u770c", pref_kana = "\u3048\u3072\u3081\u3051\u3093", pref_romaji = "Ehime",
    city_name = "\u677e\u5c71\u5e02", city_kana = "\u307e\u3064\u3084\u307e\u3057", city_romaji = "Matsuyama",
    kcity_name = "\u8208\u5c45\u5cf6\u6751",
    rcom_name = "\u6cca", rcom_kana = "\u3068\u307e\u308a", rcom_romaji = "Tomari"
  )
  labels <- function(...) {
    lines <- capture_boundary_summary(
      boundary, show_year = FALSE, show_key = FALSE, show_count = FALSE, ascii = TRUE, ...
    )
    sub("^ *`- ", "", lines[-1L])
  }
  kanji <- unlist(boundary[c("pref_name", "city_name", "kcity_name", "rcom_name")], use.names = FALSE)
  kana <- unlist(boundary[c("pref_kana", "city_kana", "kcity_name", "rcom_kana")], use.names = FALSE)
  romaji <- c("Ehime", "Matsuyama", boundary$kcity_name, "Tomari")

  expect_identical(labels(name_style = "kanji"), kanji)
  expect_identical(labels(name_style = "kana"), kana)
  expect_identical(labels(name_style = "romaji"), romaji)
  expect_identical(
    labels(name_style = c("kana", "romaji")),
    replace(paste(kana, romaji), 3L, boundary$kcity_name)
  )
  expect_identical(labels(), replace(paste(kanji, kana, romaji), 3L, boundary$kcity_name))
  expect_identical(labels(name_style = "all"), labels())
  expect_identical(
    labels(name_style = c("kanji", "romaji")),
    replace(paste(kanji, romaji), 3L, boundary$kcity_name)
  )
  expect_error(summarise_boundary(format = "tree", boundary, name_style = "other"), "should be one of")

  boundary$rcom_kana <- NULL
  expect_identical(labels(name_style = "kana"), replace(kana, 4L, "[3820102001]"))
})

test_that("summarise_boundary(format = \"tree\") displays keyless prefectures in the selected style", {
  prefectures <- data.frame(pref_romaji = c("Ehime", "Ehime", " "))
  boundary <- data.frame(key = "3820100000", pref_romaji = "Ehime", city_romaji = "Matsuyama")

  expect_identical(
    capture_boundary_summary(prefectures, name_style = "romaji", show_year = FALSE, ascii = TRUE),
    c("Agricultural community boundaries", "`- Ehime")
  )
  expect_identical(
    capture_boundary_summary(
      list(prefectures, boundary), name_style = "romaji", show_year = FALSE, ascii = TRUE
    ),
    c("Agricultural community boundaries", "`- Ehime [38] / 1", "    `- Matsuyama [38201]")
  )
})

test_that("summarise_boundary(format = \"tree\") displays prefecture names without a key", {
  prefectures <- data.frame(pref_name = c("Ehime", "Kochi", "Ehime", NA, " "))

  expect_identical(
    capture_boundary_summary(prefectures, show_year = FALSE, show_count = FALSE, ascii = TRUE),
    c("Agricultural community boundaries", "|- Ehime", "`- Kochi")
  )
  expect_identical(capture_boundary_summary(prefectures[4:5, , drop = FALSE]), character())

  boundary <- data.frame(key = "3820100000", pref_name = "Ehime", city_name = "Matsuyama")
  expect_identical(
    capture_boundary_summary(
      list(prefectures, boundary), show_year = FALSE, show_count = FALSE, ascii = TRUE
    ),
    c("Agricultural community boundaries", "|- Ehime [38]",
      "|   `- Matsuyama [38201]", "`- Kochi")
  )
  expect_error(summarise_boundary(format = "tree", boundary[c("pref_name", "city_name")]), "`key` column")
})

test_that("summarise_boundary(format = \"tree\") counts distinct displayed children at each level", {
  boundary <- data.frame(
    key = c("3820102001", "3820102001", "3820102002", "3820103001", "3820200000"),
    pref_name = "Ehime",
    city_name = c(rep("Matsuyama", 4L), "Imabari"),
    kcity_name = c(rep("Gogoshima", 3L), "Takahama", NA),
    rcom_name = c("Tomari", "Tomari", "Tomari", "Shinhama", NA)
  )

  expect_identical(
    capture_boundary_summary(
      boundary, show_year = FALSE, show_key = FALSE, ascii = TRUE, show_count = TRUE
    ),
    c(
      "Agricultural community boundaries",
      "`- Ehime / 2",
      "    |- Matsuyama / 2",
      "    |   |- Gogoshima / 2",
      "    |   |   |- Tomari",
      "    |   |   `- Tomari",
      "    |   `- Takahama / 1",
      "    |       `- Shinhama",
      "    `- Imabari"
    )
  )

  boundary$kcity_name <- NULL
  expect_identical(
    capture_boundary_summary(
      boundary, show_year = FALSE, show_key = FALSE, ascii = TRUE, show_count = TRUE
    )[3L],
    "    |- Matsuyama / 3"
  )

  prefectures <- data.frame(pref_name = c("Ehime", "Ehime", "Kochi"))
  expect_identical(
    capture_boundary_summary(prefectures, show_year = FALSE, ascii = TRUE, show_count = TRUE),
    c("Agricultural community boundaries", "|- Ehime", "`- Kochi")
  )
})

test_that("summarise_boundary(format = \"tree\") prints or saves the same tree and returns it invisibly", {
  boundary <- data.frame(pref_name = "\u611b\u5a9b\u770c")
  path <- tempfile(fileext = " tree.txt")
  on.exit(unlink(path), add = TRUE)

  console <- utils::capture.output(displayed <- withVisible(summarise_boundary(format = "tree", boundary)))
  expect_identical(console, displayed$value)
  expect_false(displayed$visible)

  console <- utils::capture.output(saved <- withVisible(summarise_boundary(format = "tree", boundary, file = path)))
  expect_identical(console, character())
  expect_identical(saved, displayed)
  expect_identical(readLines(path, encoding = "UTF-8"), displayed$value)

  expect_identical(summarise_boundary(format = "tree", boundary[FALSE, , drop = FALSE], file = path), character())
  expect_identical(readLines(path, encoding = "UTF-8"), character())
  expect_error(summarise_boundary(format = "tree", boundary, file = ""), "`file` must be a single non-empty file path")
})

test_that("summarise_boundary(format = \"tree\") limits console lines and keeps the full tree", {
  boundary <- data.frame(pref_name = c("Ehime", "Kochi", "Tokushima"))
  full <- capture_boundary_summary(boundary, show_year = FALSE, ascii = TRUE)

  preview <- utils::capture.output(result <- withVisible(
    summarise_boundary(format = "tree", boundary, show_year = FALSE, ascii = TRUE, max_lines = 2)
  ))
  expect_identical(preview, c(full[1:2], "... (2 lines omitted)"))
  expect_identical(result, list(value = full, visible = FALSE))
  expect_identical(
    capture_boundary_summary(boundary, show_year = FALSE, ascii = TRUE, max_lines = 3),
    c(full[1:3], "... (1 line omitted)")
  )
  expect_identical(
    capture_boundary_summary(boundary, show_year = FALSE, ascii = TRUE, max_lines = length(full)),
    full
  )
  expect_identical(capture_boundary_summary(boundary, max_lines = 0), "... (4 lines omitted)")

  path <- tempfile(fileext = ".txt")
  on.exit(unlink(path), add = TRUE)
  expect_identical(
    capture_boundary_summary(boundary, show_year = FALSE, ascii = TRUE, file = path, max_lines = 2),
    character()
  )
  expect_identical(readLines(path, encoding = "UTF-8"), full)
  expect_error(summarise_boundary(format = "tree", boundary, max_lines = 1.5), "`max_lines` must be a non-negative integer")
})
