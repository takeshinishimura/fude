#' Read Fude Polygon data from a ZIP file
#'
#' @description
#' `read_fude()` reads MAFF Fude Polygon data from a ZIP file and returns the
#' layers as a named list of [sf::sf()] objects. If `path` is not supplied, the
#' function downloads the ZIP file for the specified prefecture and year using
#' `pref`, `issue_year`, and `rcom_reference_year`.
#'
#' The ZIP archive may contain one or more supported spatial files in GeoJSON
#' (`.json` or `.geojson`) or FlatGeobuf (`.fgb`) format. The function also
#' works with ZIP files created manually, provided that the original file names
#' are preserved.
#'
#' @param path
#'   Path to a ZIP file containing one or more supported spatial files. If `NULL`,
#'   the file is downloaded automatically from the MAFF website using `pref`,
#'   `issue_year`, and `rcom_reference_year`.
#' @param pref
#'   Prefecture name or prefecture code used when downloading data. Ignored if
#'   `path` is supplied.
#' @param issue_year
#'   The Fude Polygon release year used in the download file name. Defaults to
#'   2026 when downloading. Ignored if `path` is supplied.
#' @param rcom_reference_year
#'   The agricultural community reference year used in the download file name
#'   and to fill missing reference years in local files. Defaults to 2025 for
#'   the default download. Supply this argument when downloading another release.
#' @param crs
#'   Coordinate reference system to transform the output layers to. If `NULL`, the
#'   original CRS is kept.
#' @param supplementary
#'   Logical. If `TRUE`, add supplementary columns such as land-use labels and
#'   polygon area.
#' @param quiet
#'   Logical. If `TRUE`, suppress messages during download and reading.
#'
#' @details
#' Recorded years are retained. Missing issue years are taken first from the
#' member name and then from the ZIP name. Missing reference years are taken
#' from `rcom_reference_year`, the member name, or the ZIP name, in that order. For example,
#' `MB0001_2026_2025_38.fgb` supplies an issue year of 2026 and a reference year
#' of 2025 even when the enclosing ZIP has a custom name. When an `MB0001`
#' member has conflicting year information, the function warns and applies
#' the same precedence.
#'
#' @returns
#'   A named list of [sf::sf()] objects with `issue_year` and `rcom_reference_year` columns.
#'
#' @examples
#' path <- system.file("extdata", "castle.zip", package = "fude")
#' d <- read_fude(path)
#'
#' @export
read_fude <- function(
  path = NULL,
  pref = NULL,
  issue_year = NULL,
  rcom_reference_year = NULL,
  crs = NULL,
  supplementary = FALSE,
  quiet = FALSE
) {
  if (!is.null(rcom_reference_year)) {
    if (
      length(rcom_reference_year) != 1L || is.na(rcom_reference_year) ||
        !grepl("^[0-9]{4}$", rcom_reference_year)
    ) {
      stop("`rcom_reference_year` must be a single four-digit year.", call. = FALSE)
    }
    rcom_reference_year <- as.integer(rcom_reference_year)
  }

  if (is.null(path)) {
    if (is.null(pref) || identical(pref, "")) {
      stop("Please specify either `path` or `pref`.", call. = FALSE)
    }

    pref_code <- get_pref_code(pref)

    if (is.null(pref_code) || is.na(pref_code)) {
      stop("Invalid `pref`.", call. = FALSE)
    }

    release <- resolve_fude_release(issue_year, rcom_reference_year)
    path <- get_fude(pref_code, release$issue_year, release$rcom_reference_year, quiet)
  }

  if (!grepl("\\.zip$|\\.001$", path, ignore.case = TRUE)) {
    stop(path, " is not a ZIP file.")
  }

  archive_name <- sub("\\.zip(\\.001)?$", "", basename(path), ignore.case = TRUE)

  exdir <- tempfile()
  dir.create(exdir)
  on.exit(unlink(exdir, recursive = TRUE), add = TRUE)

  if (grepl("\\.001$", path)) {
    path <- merge_split_zip(path, output_dir = exdir, quiet = quiet, overwrite = FALSE)
  }

  extraction_failed <- function(cnd) {
    stop("Could not extract ZIP archive ", path, ": ", conditionMessage(cnd), call. = FALSE)
  }
  tryCatch(
    utils::unzip(path, exdir = exdir),
    warning = extraction_failed,
    error = extraction_failed
  )

  geojson_files <- list.files(
    exdir,
    pattern = "\\.(json|geojson)$",
    recursive = TRUE,
    full.names = TRUE,
    ignore.case = TRUE
  )

  flatgeobuf_files <- list.files(
    exdir,
    pattern = "\\.fgb$",
    recursive = TRUE,
    full.names = TRUE,
    ignore.case = TRUE
  )

  spatial_files <- c(geojson_files, flatgeobuf_files)
  if (!length(spatial_files)) {
    stop("No GeoJSON or FlatGeobuf file found in ", path, ".", call. = FALSE)
  }

  x <- lapply(spatial_files, sf::read_sf, quiet = quiet)
  names(x) <- tools::file_path_sans_ext(basename(spatial_files))

  validate_fude(x)
  x <- normalize_fude_layers(x, archive_name = archive_name, rcom_reference_year = rcom_reference_year)

  if (isTRUE(supplementary)) {
    x <- lapply(
      x,
      \(d) {
        d$land_type <- factor(d$land_type, levels = c(100, 200))
        d$land_type_jp <- factor(
          d$land_type,
          levels = c(100, 200),
          labels = c("\u7530", "\u7551")
        )
        d
      }
    )

    pref_codes <- unique(
      stats::na.omit(
        substr(
          unlist(
            lapply(x, \(df) {
              if ("key" %in% names(df)) unique(df[["key"]]) else NULL
            }),
            use.names = FALSE
          ),
          1,
          2
        )
      )
    )

    if (length(pref_codes) == 0) {
      pref_codes <- unique(
        stats::na.omit(
          substr(
            unlist(
              lapply(x, \(df) {
                if ("local_government_cd" %in% names(df)) {
                  unique(df[["local_government_cd"]])
                } else {
                  NULL
                }
              }),
              use.names = FALSE
            ),
            1,
            2
          )
        )
      )
    }

    x <- lapply(
      x,
      \(d) {
        d$area <- fude_polygon_area(sf::st_geometry(d))

        d$a <- as.numeric(units::set_units(d$area, "a"))
        d
      }
    )
  }

  if (!is.null(crs)) {
    x <- lapply(x, transform_fude_crs, crs = crs)
  }

  return(x)
}

# get_plane_rectangular_cs <- function(
#   pref_code
# ) {
#   cs_mapping <- c(
#     "01" = 2454,
#     "02" = 2452,
#     "03" = 2452,
#     "04" = 2452,
#     "05" = 2452,
#     "06" = 2452,
#     "07" = 2451,
#     "08" = 2451,
#     "09" = 2451,
#     "10" = 2451,
#     "11" = 2451,
#     "12" = 2451,
#     "13" = 2451,
#     "14" = 2451,
#     "15" = 2450,
#     "16" = 2449,
#     "17" = 2449,
#     "18" = 2448,
#     "19" = 2450,
#     "20" = 2450,
#     "21" = 2449,
#     "22" = 2450,
#     "23" = 2449,
#     "24" = 2448,
#     "25" = 2448,
#     "26" = 2448,
#     "27" = 2448,
#     "28" = 2447,
#     "29" = 2448,
#     "30" = 2448,
#     "31" = 2447,
#     "32" = 2445,
#     "33" = 2447,
#     "34" = 2445,
#     "35" = 2445,
#     "36" = 2446,
#     "37" = 2446,
#     "38" = 2446,
#     "39" = 2446,
#     "40" = 2444,
#     "41" = 2444,
#     "42" = 2443,
#     "43" = 2444,
#     "44" = 2444,
#     "45" = 2444,
#     "46" = 2444,
#     "47" = 2457
#   )

#   pref_code <- sprintf("%02d", as.integer(pref_code))
#   unname(cs_mapping[[pref_code]])
# }

.onLoad <- function(libname, pkgname) {
  utils::globalVariables(c(".data"))
  NULL
}
