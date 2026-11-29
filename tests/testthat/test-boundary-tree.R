capture_boundary_tree <- function(...) {
  utils::capture.output(boundary_tree(...))
}

test_that("boundary_tree() shows counts by default and distinguishes same-name communities", {
  boundary <- data.frame(
    key = c("3820102002", "3820102001", "3820102001"),
    pref_name = "\u611b\u5a9b\u770c",
    city_name = "\u677e\u5c71\u5e02",
    kcity_name = "\u8208\u5c45\u5cf6\u6751",
    rcom_name = "\u6cca",
    rcom_romaji = "Tomari",
    rcom_year = 2025L,
    boundary_data_year = 2026L
  )

  expect_identical(
    capture_boundary_tree(boundary),
    c(
      "Agricultural community boundaries (rcom_year = 2025, boundary_data_year = 2026)",
      "\u2514\u2500\u2500 \u611b\u5a9b\u770c [38] / 1",
      "    \u2514\u2500\u2500 \u677e\u5c71\u5e02 [38201] / 1",
      "        \u2514\u2500\u2500 \u8208\u5c45\u5cf6\u6751 [3820102] / 2",
      "            \u251c\u2500\u2500 \u6cca [3820102001] Tomari",
      "            \u2514\u2500\u2500 \u6cca [3820102002] Tomari"
    )
  )
})

test_that("boundary_tree() handles lists with different reference years and CRSs", {
  old <- sf::st_sf(
    key = "3820701019", pref_name = "Ehime", city_name = "Ozu",
    kcity_name = "Ozu", rcom_name = "Yunoki-machi", rcom_year = 2020L,
    boundary_data_year = 2020L,
    geometry = sf::st_sfc(sf::st_point(c(0, 0)), crs = 4326)
  )
  recent <- sf::st_transform(old, 3857)
  recent$rcom_name <- "Yunoki"
  recent$rcom_year <- "2025"
  recent$boundary_data_year <- "2025"

  lines <- capture_boundary_tree(
    list(old, recent), show_year = FALSE, show_key = FALSE, show_count = FALSE, ascii = TRUE
  )
  expect_identical(
    lines[c(1L, 5L, 6L, 10L)],
    c(
      "Agricultural community boundaries (rcom_year = 2020)",
      "            `-- Yunoki-machi",
      "Agricultural community boundaries (rcom_year = 2025)",
      "            `-- Yunoki"
    )
  )
  expect_identical(
    capture_boundary_tree(old, show_year = FALSE, show_count = FALSE)[1L],
    "Agricultural community boundaries"
  )
  expect_identical(
    capture_boundary_tree(list(old, recent), show_year = TRUE, show_count = FALSE)[c(1L, 6L)],
    c(
      "Agricultural community boundaries (rcom_year = 2020, boundary_data_year = 2020)",
      "Agricultural community boundaries (rcom_year = 2025, boundary_data_year = 2025)"
    )
  )

  updated <- recent
  updated$boundary_data_year <- 2026L
  expect_identical(
    capture_boundary_tree(list(recent, updated), show_year = TRUE, show_count = FALSE)[1L],
    "Agricultural community boundaries (rcom_year = 2025, boundary_data_year = 2025, 2026)"
  )
})

test_that("boundary_tree() stops at the boundary level and labels unnamed regions by code", {
  boundary <- data.frame(
    key = c("3820100000", "3820201000", "3820499999"),
    pref_name = "Ehime",
    city_name = c("Matsuyama", "Imabari", "Yawatahama"),
    kcity_name = c(NA, "Imabari", NA),
    rcom_name = NA_character_
  )

  expect_identical(
    capture_boundary_tree(
      boundary, show_year = FALSE, show_key = FALSE, show_count = FALSE, ascii = TRUE
    ),
    c(
      "Agricultural community boundaries",
      "`-- Ehime",
      "    |-- Matsuyama",
      "    |-- Imabari",
      "    |   `-- Imabari",
      "    `-- Yawatahama",
      "        `-- [3820499]",
      "            `-- [3820499999]"
    )
  )
  expect_identical(capture_boundary_tree(boundary[FALSE, ]), character())
  expect_identical(
    capture_boundary_tree(boundary, show_year = TRUE, show_count = FALSE)[1L],
    "Agricultural community boundaries (rcom_year = unknown, boundary_data_year = unknown)"
  )
  expect_error(boundary_tree(boundary["key"]), "Missing boundary columns")
})

test_that("boundary_tree() skips levels whose name columns are absent", {
  boundary <- data.frame(
    key = c("3820102001", "3820102002"),
    pref_name = "Ehime",
    city_name = "Matsuyama",
    rcom_name = c("Mitonodai", "Tomari")
  )
  tree <- c(
    "Agricultural community boundaries",
    "`-- Ehime",
    "    `-- Matsuyama"
  )

  expect_identical(
    capture_boundary_tree(
      boundary[c("key", "pref_name", "city_name")],
      show_year = FALSE, show_key = FALSE, show_count = FALSE, ascii = TRUE
    ),
    tree
  )
  expect_identical(
    capture_boundary_tree(
      boundary, show_year = FALSE, show_key = FALSE, show_count = FALSE, ascii = TRUE
    ),
    c(tree, "        |-- Mitonodai", "        `-- Tomari")
  )

  boundary$kcity_name <- "Gogoshima"
  boundary$rcom_name <- NULL
  expect_identical(
    capture_boundary_tree(
      boundary, show_year = FALSE, show_key = FALSE, show_count = FALSE, ascii = TRUE
    ),
    c(tree, "        `-- Gogoshima")
  )

  boundary$rcom_romaji <- c("Mitonodai", "Tomari")
  expect_identical(
    capture_boundary_tree(
      boundary, show_year = FALSE, show_key = FALSE, show_count = FALSE, ascii = TRUE
    ),
    c(
      tree,
      "        `-- Gogoshima",
      "            |-- [3820102001] Mitonodai",
      "            `-- [3820102002] Tomari"
    )
  )
  expect_identical(
    capture_boundary_tree(
      boundary, show_romaji = FALSE, show_year = FALSE,
      show_key = FALSE, show_count = FALSE, ascii = TRUE
    ),
    c(tree, "        `-- Gogoshima")
  )
})

test_that("boundary_tree() displays prefecture names without a key", {
  prefectures <- data.frame(pref_name = c("Ehime", "Kochi", "Ehime", NA, " "))

  expect_identical(
    capture_boundary_tree(prefectures, show_year = FALSE, show_count = FALSE, ascii = TRUE),
    c("Agricultural community boundaries", "|-- Ehime", "`-- Kochi")
  )
  expect_identical(capture_boundary_tree(prefectures[4:5, , drop = FALSE]), character())

  boundary <- data.frame(key = "3820100000", pref_name = "Ehime", city_name = "Matsuyama")
  expect_identical(
    capture_boundary_tree(
      list(prefectures, boundary), show_year = FALSE, show_count = FALSE, ascii = TRUE
    ),
    c("Agricultural community boundaries", "|-- Ehime [38]",
      "|   `-- Matsuyama [38201]", "`-- Kochi")
  )
  expect_error(boundary_tree(boundary[c("pref_name", "city_name")]), "`key` column")
})

test_that("boundary_tree() counts distinct displayed children at each level", {
  boundary <- data.frame(
    key = c("3820102001", "3820102001", "3820102002", "3820103001", "3820200000"),
    pref_name = "Ehime",
    city_name = c(rep("Matsuyama", 4L), "Imabari"),
    kcity_name = c(rep("Gogoshima", 3L), "Takahama", NA),
    rcom_name = c("Tomari", "Tomari", "Tomari", "Shinhama", NA)
  )

  expect_identical(
    capture_boundary_tree(
      boundary, show_year = FALSE, show_key = FALSE, ascii = TRUE, show_count = TRUE
    ),
    c(
      "Agricultural community boundaries",
      "`-- Ehime / 2",
      "    |-- Matsuyama / 2",
      "    |   |-- Gogoshima / 2",
      "    |   |   |-- Tomari",
      "    |   |   `-- Tomari",
      "    |   `-- Takahama / 1",
      "    |       `-- Shinhama",
      "    `-- Imabari"
    )
  )

  boundary$kcity_name <- NULL
  expect_identical(
    capture_boundary_tree(
      boundary, show_year = FALSE, show_key = FALSE, ascii = TRUE, show_count = TRUE
    )[3L],
    "    |-- Matsuyama / 3"
  )

  prefectures <- data.frame(pref_name = c("Ehime", "Ehime", "Kochi"))
  expect_identical(
    capture_boundary_tree(prefectures, show_year = FALSE, ascii = TRUE, show_count = TRUE),
    c("Agricultural community boundaries", "|-- Ehime", "`-- Kochi")
  )
})

test_that("boundary_tree() prints or saves the same tree and returns it invisibly", {
  boundary <- data.frame(pref_name = "\u611b\u5a9b\u770c")
  path <- tempfile(fileext = " tree.txt")
  on.exit(unlink(path), add = TRUE)

  console <- utils::capture.output(displayed <- withVisible(boundary_tree(boundary)))
  expect_identical(console, displayed$value)
  expect_false(displayed$visible)

  console <- utils::capture.output(saved <- withVisible(boundary_tree(boundary, file = path)))
  expect_identical(console, character())
  expect_identical(saved, displayed)
  expect_identical(readLines(path, encoding = "UTF-8"), displayed$value)

  expect_identical(boundary_tree(boundary[FALSE, , drop = FALSE], file = path), character())
  expect_identical(readLines(path, encoding = "UTF-8"), character())
  expect_error(boundary_tree(boundary, file = ""), "`file` must be a single non-empty file path")
})

test_that("boundary_tree() limits console lines and keeps the full tree", {
  boundary <- data.frame(pref_name = c("Ehime", "Kochi", "Tokushima"))
  full <- capture_boundary_tree(boundary, show_year = FALSE, ascii = TRUE)

  preview <- utils::capture.output(result <- withVisible(
    boundary_tree(boundary, show_year = FALSE, ascii = TRUE, max_lines = 2)
  ))
  expect_identical(preview, c(full[1:2], "... (2 lines omitted)"))
  expect_identical(result, list(value = full, visible = FALSE))
  expect_identical(
    capture_boundary_tree(boundary, show_year = FALSE, ascii = TRUE, max_lines = 3),
    c(full[1:3], "... (1 line omitted)")
  )
  expect_identical(
    capture_boundary_tree(boundary, show_year = FALSE, ascii = TRUE, max_lines = length(full)),
    full
  )
  expect_identical(capture_boundary_tree(boundary, max_lines = 0), "... (4 lines omitted)")

  path <- tempfile(fileext = ".txt")
  on.exit(unlink(path), add = TRUE)
  expect_identical(
    capture_boundary_tree(boundary, show_year = FALSE, ascii = TRUE, file = path, max_lines = 2),
    character()
  )
  expect_identical(readLines(path, encoding = "UTF-8"), full)
  expect_error(boundary_tree(boundary, max_lines = 1.5), "`max_lines` must be a non-negative integer")
})
