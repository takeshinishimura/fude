with_fude_download_cache <- function(code) {
  cache <- tempfile("fude-cache-")
  dir.create(cache)
  on.exit(unlink(cache, recursive = TRUE), add = TRUE)

  path <- system.file("extdata", "castle.zip", package = "fude")
  bytes <- readBin(path, "raw", n = file.size(path))
  parts <- list(bytes[1:100], bytes[101:200], bytes[-(1:200)])
  code(cache, bytes, parts)
}

test_that("automatic downloads resolve the default release and reference year", {
  default_release <- list(issue_year = 2026L, rcom_reference_year = 2025L)
  expect_identical(resolve_fude_release(NULL, NULL), default_release)
  expect_identical(resolve_fude_release(2026, NULL), default_release)
  expect_error(resolve_fude_release(2025, NULL), "Specify.*rcom_reference_year")
  expect_error(resolve_fude_release(c(2025, 2026), NULL), "`issue_year`.*four-digit year")

  with_fude_download_cache(function(cache, bytes, parts) {
    old_wd <- setwd(cache)
    on.exit(setwd(old_wd), add = TRUE)
    writeBin(bytes, "MB0001_2026_2025_38.zip")

    d <- read_fude(pref = "38", quiet = TRUE)
    expect_true(all(vapply(d, \(layer) all(layer$rcom_reference_year == 2025L), logical(1))))

    writeBin(bytes, "MB0001_2025_2020_38.zip")
    explicit <- read_fude(pref = "38", issue_year = 2025, rcom_reference_year = 2020, quiet = TRUE)
    expect_true(all(vapply(explicit, \(layer) all(layer$rcom_reference_year == 2020L), logical(1))))

    expect_error(read_fude(pref = "38", year = 2025, quiet = TRUE), "unused argument")
  })
})

test_that("land improvement downloads use the project-specific ZIP and reuse the cache", {
  with_fude_download_cache(function(cache, bytes, parts) {
    urls <- character()
    download <- function(url, destfile, mode, quiet) {
      urls <<- c(urls, url)
      writeBin(bytes, destfile)
      0L
    }

    national <- get_land_improvement("38", "national", NULL, TRUE, cache, download)
    prefectural <- get_land_improvement("38", "prefectural", 2025L, TRUE, cache, download)
    archive_names <- c("MC0001_2024_2025_38.zip", "MC0002_2024_2025_38.zip")
    expect_identical(basename(c(national, prefectural)), archive_names)
    expect_identical(urls, paste0("https://www.maff.go.jp/j/tokei/census/shuraku_data/2025/mc/", archive_names))
    expect_identical(get_land_improvement("38", "national", NULL, TRUE, cache, download), national)
    expect_length(urls, 2L)

    expect_error(get_land_improvement("14", "national", NULL, TRUE, cache, download), "does not list.*national.*14")
    expect_error(get_land_improvement("13", "prefectural", NULL, TRUE, cache, download), "does not list.*prefectural.*13")
    expect_length(urls, 2L)
  })

  expect_error(read_fude(pref = "38", project_type = c("national", "prefectural")), "project_type")
  expect_error(read_fude(pref = "38", project_type = "national", issue_year = 2026), "issue_year.*only")
  expect_error(read_fude(pref = "38", project_type = "national", rcom_reference_year = 2020), "rcom_reference_year = 2025")
})

test_that("merge_split_zip() keeps incomplete archives out of the destination", {
  with_fude_download_cache(function(cache, bytes, parts) {
    target <- file.path(cache, "fixture.zip")
    part_paths <- paste0(target, sprintf(".%03d", seq_along(parts)))

    writeBin(parts[[1L]], part_paths[1L])
    expect_error(merge_split_zip(part_paths[1L], quiet = TRUE), "incomplete or invalid")
    expect_false(file.exists(target))
    expect_true(file.exists(part_paths[1L]))
    expect_error(merge_split_zip(part_paths[1L], output_dir = NA), "output_dir")

    writeBin(parts[[3L]], part_paths[3L])
    expect_error(merge_split_zip(part_paths[1L], quiet = TRUE), "missing or not consecutive")

    writeBin(parts[[2L]], part_paths[2L])
    result <- merge_split_zip(part_paths[1L], quiet = TRUE)
    expect_identical(readBin(result, "raw", n = file.size(result)), bytes)
    expect_true(all(file.exists(part_paths)))
  })
})

test_that("merge_split_zip() replaces an existing file only after successful assembly", {
  with_fude_download_cache(function(cache, bytes, parts) {
    target <- file.path(cache, "fixture.zip")
    part_paths <- paste0(target, sprintf(".%03d", seq_along(parts)))
    original <- charToRaw("existing file")
    writeBin(original, target)
    writeBin(parts[[1L]], part_paths[1L])

    expect_error(merge_split_zip(part_paths[1L], quiet = TRUE, overwrite = FALSE), "already exists")
    if (!interactive()) {
      expect_error(merge_split_zip(part_paths[1L], quiet = TRUE), "already exists.*overwrite")
    }
    expect_error(merge_split_zip(part_paths[1L], quiet = TRUE, overwrite = NA), "`overwrite`")
    expect_error(
      merge_split_zip(part_paths[1L], quiet = TRUE, overwrite = TRUE),
      "incomplete or invalid"
    )
    expect_identical(readBin(target, "raw", n = file.size(target)), original)

    writeBin(parts[[2L]], part_paths[2L])
    writeBin(parts[[3L]], part_paths[3L])
    result <- merge_split_zip(part_paths[1L], quiet = TRUE, overwrite = TRUE)
    expect_identical(
      normalizePath(result, winslash = "/", mustWork = TRUE),
      normalizePath(target, winslash = "/", mustWork = TRUE)
    )
    expect_identical(readBin(target, "raw", n = file.size(target)), bytes)
  })
})

test_that("read_fude() assembles split ZIPs away from an existing archive", {
  with_fude_download_cache(function(cache, bytes, parts) {
    target <- file.path(cache, "fixture.zip")
    part_paths <- paste0(target, sprintf(".%03d", seq_along(parts)))
    original <- charToRaw("existing file")
    writeBin(original, target)
    for (i in seq_along(parts)) {
      writeBin(parts[[i]], part_paths[i])
    }

    result <- read_fude(part_paths[1L], quiet = TRUE)
    expect_named(result, c("2021_382019", "2022_382019", "2022_382078"))
    expect_identical(readBin(target, "raw", n = file.size(target)), original)
  })
})

test_that("merge completion paths abbreviate only the home directory", {
  user_home <- path.expand("~")
  archive <- "MB0001_2026_2025_38.zip"
  expect_identical(abbreviate_home_path(file.path(user_home, archive)), paste0("~/", archive))
  expect_identical(
    abbreviate_home_path(file.path(user_home, "data", archive)),
    paste0("~/data/", archive)
  )

  neighboring_path <- file.path(paste0(user_home, "-other"), archive)
  expect_identical(abbreviate_home_path(neighboring_path), neighboring_path)
  expect_identical(abbreviate_home_path(file.path("data", archive)), file.path("data", archive))
})

test_that("automatic downloads fill a gap and reuse the completed ZIP", {
  with_fude_download_cache(function(cache, bytes, parts) {
    target <- file.path(cache, "MB0001_2026_2025_38.zip")
    writeBin(parts[[1L]], paste0(target, ".001"))
    writeBin(parts[[3L]], paste0(target, ".003"))

    requested <- character()
    download <- function(url, destfile, mode, quiet) {
      requested <<- c(requested, basename(url))
      writeBin(parts[[2L]], destfile)
      0L
    }

    result <- get_fude("38", 2026L, 2025L, TRUE, cache, download)
    expect_identical(requested, paste0(basename(target), ".002"))
    expect_identical(readBin(result, "raw", n = file.size(result)), bytes)

    no_download <- function(...) stop("Cache should be reused")
    expect_identical(get_fude("38", 2026L, 2025L, TRUE, cache, no_download), result)

    unlink(result)
    result <- get_fude("38", 2026L, 2025L, TRUE, cache, no_download)
    expect_identical(readBin(result, "raw", n = file.size(result)), bytes)
  })
})

test_that("interrupted downloads leave completed parts available for the next call", {
  with_fude_download_cache(function(cache, bytes, parts) {
    target <- file.path(cache, "MB0001_2026_2025_38.zip")
    requested <- integer()
    fail <- TRUE
    download <- function(url, destfile, mode, quiet) {
      index <- as.integer(sub("^.*\\.", "", url))
      requested <<- c(requested, index)
      if (fail && index == 2L) {
        writeBin(parts[[index]][1:10], destfile)
        stop("Connection interrupted")
      }
      writeBin(parts[[index]], destfile)
      0L
    }

    expect_error(
      get_fude("38", 2026L, 2025L, TRUE, cache, download),
      "\\.002: Connection interrupted"
    )
    expect_true(file.exists(paste0(target, ".001")))
    expect_false(file.exists(paste0(target, ".002")))
    expect_false(file.exists(target))

    fail <- FALSE
    result <- get_fude("38", 2026L, 2025L, TRUE, cache, download)
    expect_identical(requested, c(1L, 2L, 2L, 3L))
    expect_identical(readBin(result, "raw", n = file.size(result)), bytes)
  })
})

test_that("a regular ZIP is checked before replacing a cached file", {
  with_fude_download_cache(function(cache, bytes, parts) {
    target <- file.path(cache, "MB0001_2025_2020_38.zip")
    writeBin(parts[[1L]], target)
    expect_error(read_fude(target, quiet = TRUE), "Could not extract ZIP archive")

    bad_download <- function(url, destfile, mode, quiet) {
      writeBin(parts[[2L]], destfile)
      0L
    }
    expect_error(
      get_fude("38", 2025L, 2020L, TRUE, cache, bad_download),
      "downloaded ZIP could not be read"
    )
    expect_identical(readBin(target, "raw", n = file.size(target)), parts[[1L]])

    download <- function(url, destfile, mode, quiet) {
      writeBin(bytes, destfile)
      0L
    }
    result <- get_fude("38", 2025L, 2020L, TRUE, cache, download)
    expect_identical(readBin(result, "raw", n = file.size(result)), bytes)
  })
})
