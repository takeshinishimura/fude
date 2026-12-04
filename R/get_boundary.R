#' Get agricultural community boundary data
#'
#' @description
#' `get_boundary()` downloads and reads one or more MAFF agricultural community
#' boundary datasets and returns them as a named list of [sf::sf()] objects.
#' The target prefectures are determined from `data`.
#'
#' @param data
#'   A Fude Polygon data object returned by [read_fude()], a vector of numeric
#'   prefecture codes, or a character vector of prefecture codes, Japanese
#'   prefecture names, municipality codes, or ten-character boundary keys.
#' @param boundary_year
#'   The source data year of the boundary dataset, as encoded in the MAFF
#'   file name. If `NULL`, the value of `rcom_reference_year` is used.
#' @param rcom_reference_year
#'   The reference year that defines the agricultural communities in the
#'   dataset, as encoded in the MAFF file name.
#'   Supply a single numeric or character year listed in [rcom_year_id].
#' @param boundary_type
#'   Integer specifying the boundary level to read: `1` for agricultural
#'   community, `2` for former municipality, and `3` for municipality.
#' @param path
#'   Path to a directory containing boundary ZIP files. If `NULL`, ZIP files are
#'   downloaded automatically.
#' @param suffix
#'   Logical. If `FALSE`, suffixes are removed from romaji municipality names,
#'   such as `"-shi"` and `"-ku"`.
#' @param crs
#'   Coordinate reference system to transform the output data to. If `NULL`, the
#'   source CRS is kept.
#' @param encoding
#'   Character encoding of the source shapefile attributes, such as `"CP932"`.
#' @param quiet
#'   Logical. If `TRUE`, suppress messages during download and reading.
#'
#' @details
#' In `MA0001_2025_2025_38.zip`, the first `2025` is the source data year
#' (`boundary_year`), and the second `2025` is the agricultural community
#' reference year (`rcom_reference_year`). MAFF records the publication date separately.
#'
#' @returns
#'   A named list of [sf::sf()] objects. Each object includes the
#'   `boundary_year` and `rcom_reference_year` columns.
#'
#' @examplesIf interactive()
#' path <- system.file("extdata", "castle.zip", package = "fude")
#' d <- read_fude(path)
#' b <- get_boundary(d)
#'
#' @export
get_boundary <- function(
  data,
  boundary_year = NULL,
  rcom_reference_year = 2025L,
  boundary_type = 1,
  path = NULL,
  suffix = TRUE,
  crs = NULL,
  encoding = "CP932",
  quiet = FALSE
) {
  supported_years <- sort(unique(fude::rcom_year_id$rcom_reference_year))
  if (
    length(rcom_reference_year) != 1L ||
    !(is.numeric(rcom_reference_year) || is.character(rcom_reference_year)) ||
    !rcom_reference_year %in% supported_years
  ) {
    stop(
      "`rcom_reference_year` must be one of: ", paste(supported_years, collapse = ", "), ".",
      call. = FALSE
    )
  }

  pref_codes <- fude_to_pref_code(data)

  if (length(pref_codes) == 0) {
    stop("No prefecture code could be determined from `data`.")
  }

  if (is.null(boundary_year)) {
    boundary_year <- rcom_reference_year
  }

  x <- lapply(
    pref_codes,
    \(d) {
      read_boundary(
        d,
        boundary_year,
        rcom_reference_year,
        boundary_type,
        path,
        suffix,
        crs,
        encoding,
        quiet
      )
    }
  ) |>
    stats::setNames(
      sprintf(
        "MA000%s_%s_%s_%s",
        boundary_type,
        boundary_year,
        rcom_reference_year,
        pref_codes
      )
    )

  return(x)
}

read_boundary <- function(
  pref_code,
  boundary_year,
  rcom_reference_year,
  boundary_type,
  path,
  suffix,
  crs,
  encoding,
  quiet
) {
  url <- sprintf(
    ifelse(
      rcom_reference_year %in% c(2020, 2015, 2010),
#     "https://www.machimura.maff.go.jp/shurakudata/%s/ma/MA000%s_%s_%s_%s.zip",
      "https://www.maff.go.jp/j/tokei/census/shuraku_data/%s/ma/MA000%s_%s_%s_%s.zip",
      "https://www.maff.go.jp/j/tokei/census/shuraku_data/%s/ma/MA000%s_%s_%s_%s.zip"
    ),
    rcom_reference_year,
    boundary_type,
    boundary_year,
    rcom_reference_year,
    pref_code
  )

  zipfile <- tempfile(fileext = ".zip")
  exdir <- tempfile()
  dir.create(exdir)

  on.exit(unlink(c(zipfile, exdir), recursive = TRUE, force = TRUE), add = TRUE)

  homepath <- file.path(getwd(), basename(url))

  if (is.null(path)) {
    if (!file.exists(homepath)) {
      utils::download.file(url, homepath, mode = "wb", quiet = quiet)
    }

    ok <- file.copy(homepath, zipfile, overwrite = TRUE)
    if (!ok) {
      stop("Failed to copy downloaded ZIP file: ", homepath)
    }
  } else {
    source_zip <- file.path(path, basename(url))

    if (!file.exists(source_zip)) {
      stop("ZIP file not found: ", source_zip)
    }

    ok <- file.copy(source_zip, zipfile, overwrite = TRUE)
    if (!ok) {
      stop("Failed to copy ZIP file: ", source_zip)
    }
  }

  utils::unzip(zipfile, exdir = exdir)

  shp_files <- list.files(
    exdir,
    pattern = "\\.shp$",
    recursive = TRUE,
    full.names = TRUE,
    ignore.case = TRUE
  )

  if (length(shp_files) != 1) {
    stop(
      ifelse(
        length(shp_files) > 1,
        "Multiple shapefiles found.",
        "No shapefile found in the ZIP archive."
      )
    )
  }

  x <- sf::read_sf(
    shp_files,
    quiet = quiet,
    options = paste0("ENCODING=", encoding)
  ) |>
    dplyr::rename_with(tolower) |>
    (\(d) {
      if (boundary_type == 2) {
        d |>
          dplyr::mutate(
            rcom = "000",
            rcom_name = NA_character_,
            rcom_kana = NA_character_,
            rcom_romaji = NA_character_
          )
      } else if (boundary_type == 3) {
        d |>
          dplyr::mutate(
            kcity = "00",
            rcom = "000",
            kcity_name = NA_character_,
            rcom_name = NA_character_,
            rcom_kana = NA_character_,
            rcom_romaji = NA_character_
          )
      } else {
        d
      }
    })() |>
    add_boundary_names(boundary_type, rcom_reference_year) |>
    dplyr::mutate(
      dplyr::across(
        dplyr::any_of(c(
          "pref_name", "pref_kana", "pref_romaji",
          "city_name", "city_kana", "city_romaji",
          "kcity_name",
          "rcom_name", "rcom_kana", "rcom_romaji"
        )),
        \(col) factor(col, levels = unique(stats::na.omit(col)))
      ),
    ) |>
    dplyr::select(
      .data$key, .data$pref, .data$city, .data$kcity, .data$rcom,
      .data$pref_name, .data$city_name, .data$kcity_name, .data$rcom_name,
      .data$pref_kana, .data$city_kana, .data$rcom_kana,
      .data$pref_romaji, .data$city_romaji, .data$rcom_romaji,
      dplyr::any_of("hinintei"),
      .data$geometry
    ) |>
    dplyr::mutate(
      boundary_year = boundary_year,
      rcom_reference_year = rcom_reference_year
    ) |>
    dplyr::arrange(.data$key)

  if (isFALSE(suffix) && "city_romaji" %in% names(x)) {
    levels(x$city_romaji) <- levels(x$city_romaji) |>
      remove_romaji_suffix()
  }

  transform_fude_crs(x, crs)
}

add_boundary_names <- function(
  data,
  boundary_type,
  rcom_reference_year
) {
  data <- normalize_fude_keys(data, "the boundary file")
  tables <- switch(
    as.character(boundary_type),
    "1" = list(years = fude::rcom_year_id, names = fude::rcom_id_table),
    "2" = list(years = fude::kcity_year_id, names = fude::kcity_id_table),
    "3" = list(years = fude::city_year_id, names = fude::city_id_table),
    stop("`boundary_type` must be 1, 2, or 3.", call. = FALSE)
  )

  name_cols <- c("pref_kana", "city_kana", "pref_romaji", "city_romaji")
  if (boundary_type == 1L) {
    name_cols <- c(name_cols, "rcom_kana", "rcom_romaji")
  }
  name_cols <- setdiff(name_cols, names(data))
  if (!length(name_cols)) {
    return(data)
  }

  lookup <- tables$years |>
    dplyr::filter(.data$rcom_reference_year == !!rcom_reference_year) |>
    dplyr::left_join(tables$names, by = "id") |>
    dplyr::select(dplyr::all_of(c("key", name_cols))) |>
    normalize_fude_keys("the boundary name lookup") |>
    dplyr::filter(.data$key %in% data[["key"]]) |>
    collapse_boundary_names()

  assert_unique_fude_keys(lookup$key, "the boundary name lookup")
  dplyr::left_join(data, lookup, by = "key", na_matches = "never")
}

collapse_boundary_names <- function(
  lookup
) {
  lookup <- lookup |>
    dplyr::mutate(
      dplyr::across(-dplyr::all_of("key"), \(col) dplyr::na_if(trimws(as.character(col)), ""))
    ) |>
    dplyr::distinct()

  duplicate_keys <- unique(lookup$key[duplicated(lookup$key)])
  if (!length(duplicate_keys)) {
    return(lookup)
  }

  repeated <- lookup$key %in% duplicate_keys
  resolved <- lookup[repeated, , drop = FALSE] |>
    dplyr::group_by(.data$key) |>
    dplyr::summarise(
      dplyr::across(dplyr::everything(), resolve_boundary_attribute),
      .groups = "drop"
    )

  dplyr::bind_rows(lookup[!repeated, , drop = FALSE], resolved)
}
