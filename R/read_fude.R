#' Read Fude Polygon or land improvement project data from a ZIP file
#'
#' @description
#' `read_fude()` reads MAFF Fude Polygon or land improvement project polygon
#' data from a ZIP file and returns the layers as a named list of [sf::sf()]
#' objects. Supply `pref` to download a ZIP file. Use `project_type` to select
#' a land improvement project dataset.
#'
#' The ZIP archive may contain one or more supported spatial files in GeoJSON
#' (`.json` or `.geojson`) or FlatGeobuf (`.fgb`) format. The function also
#' works with ZIP files created manually, provided that the original file names
#' are preserved.
#'
#' @param path
#'   Path to a ZIP file containing one or more supported spatial files. If `NULL`,
#'   a ZIP file is downloaded from the MAFF website and cached in the current
#'   working directory.
#' @param pref
#'   Prefecture name or prefecture code used when downloading data. Ignored if
#'   `path` is supplied.
#' @param issue_year
#'   The Fude Polygon release year used in the download file name. Defaults to
#'   2026 when downloading Fude polygons. Ignored if `path` is supplied.
#' @param rcom_reference_year
#'   The agricultural community reference year used in the download file name
#'   and to fill missing reference years in local files. Defaults to 2025 for
#'   the default download. Supply this argument when downloading another Fude
#'   Polygon release. Land improvement project downloads use the 2025 reference year.
#' @param crs
#'   Coordinate reference system to transform the output layers to. If `NULL`, the
#'   original CRS is kept.
#' @param supplementary
#'   Logical. If `TRUE`, calculate polygon areas and add land-use labels when
#'   `land_type` is available.
#' @param quiet
#'   Logical. If `TRUE`, suppress messages during download and reading.
#' @param project_type
#'   For automatic downloads, use `"national"` for nationally administered
#'   land improvement projects or `"prefectural"` for prefecturally administered
#'   projects. Both use the 2024 source data. The default, `NULL`, downloads Fude
#'   polygons. Ignored if `path` is supplied.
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
#' Land improvement project ZIPs from [MAFF's data page](https://www.maff.go.jp/j/tokei/census/shuraku_data/2025/mc/)
#' are identified by an `MC` file name, such as `MC0001_2024_2025_38.fgb`.
#' Their column names are standardized to lowercase. The official `uuid`
#' identifies a project polygon. The `key` column identifies the agricultural
#' community and preserves leading zeros. In the example name, 2024 is the
#' source `data_year` and 2025 is the `rcom_reference_year`. The source `area`
#' is preserved. With `supplementary = TRUE`, the areas calculated from
#' geometries are given in square metres in `geometry_area` and in ares in `a`.
#'
#' @returns
#'   A named list of [sf::sf()] objects with `rcom_reference_year` and
#'   `local_government_cd` columns. Fude Polygon layers include `issue_year`.
#'   Land improvement project layers include `data_year`.
#'
#' @examples
#' path <- system.file("extdata", "castle.zip", package = "fude")
#' d <- read_fude(path, quiet = TRUE)
#'
#' @examplesIf FALSE
#' national <- read_fude(pref = "38", project_type = "national")
#' prefectural <- read_fude(pref = "38", project_type = "prefectural")
#' local <- read_fude("~/MC0001_2024_2025_38.zip")
#'
#' @export
read_fude <- function(
  path = NULL,
  pref = NULL,
  issue_year = NULL,
  rcom_reference_year = NULL,
  crs = NULL,
  supplementary = FALSE,
  quiet = FALSE,
  project_type = NULL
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

    if (is.null(project_type)) {
      release <- resolve_fude_release(issue_year, rcom_reference_year)
      path <- get_fude(pref_code, release$issue_year, release$rcom_reference_year, quiet)
    } else {
      if (!is.character(project_type) || length(project_type) != 1L ||
          !project_type %in% c("national", "prefectural")) {
        stop("`project_type` must be either \"national\" or \"prefectural\".", call. = FALSE)
      }
      if (!is.null(issue_year)) {
        stop("Use `issue_year` only for Fude Polygon downloads.", call. = FALSE)
      }
      path <- get_land_improvement(pref_code, project_type, rcom_reference_year, quiet)
    }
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

  project_prefix <- "MC[0-9]{4}"
  project_members <- lapply(names(x), fude_archive_years, prefix = project_prefix)
  project_archive <- fude_archive_years(archive_name, project_prefix)
  is_project <- vapply(project_members, \(years) !is.na(years[["year"]]), logical(1))
  if (!is.na(project_archive[["year"]])) {
    is_project <- is_project | !vapply(x, \(layer) "polygon_uuid" %in% names(layer), logical(1))
  }

  if (any(!is_project)) {
    validate_fude(x[!is_project])
    x[!is_project] <- normalize_fude_layers(
      x[!is_project], archive_name = archive_name, rcom_reference_year = rcom_reference_year
    )
  }
  for (i in which(is_project)) {
    x[[i]] <- normalize_land_improvement_layer(
      x[[i]], names(x)[i], project_members[[i]], project_archive, rcom_reference_year
    )
  }

  if (isTRUE(supplementary)) {
    x <- Map(function(d, project) {
      if ("land_type" %in% names(d)) {
        d$land_type <- factor(d$land_type, levels = c(100, 200))
        d$land_type_jp <- factor(
          d$land_type,
          levels = c(100, 200),
          labels = c("\u7530", "\u7551")
        )
      }

      calculated_area <- fude_polygon_area(sf::st_geometry(d))
      d[[if (project) "geometry_area" else "area"]] <- calculated_area
      d$a <- as.numeric(units::set_units(calculated_area, "a"))
      d
    }, x, is_project)
  }

  if (!is.null(crs)) {
    x <- lapply(x, transform_fude_crs, crs = crs)
  }

  return(x)
}

normalize_land_improvement_layer <- function(
  layer,
  name,
  member_years,
  archive_years,
  reference_year
) {
  columns <- tolower(names(layer))
  if (anyDuplicated(columns)) {
    stop("Duplicate column names after converting layer ", name, " to lowercase.", call. = FALSE)
  }
  names(layer) <- columns
  if (!all(c("uuid", "key") %in% columns)) {
    stop("Land improvement layer ", name, " must contain `uuid` and `key` columns.", call. = FALSE)
  }
  layer <- normalize_fude_keys(layer, paste("land improvement layer", name), allow_missing = TRUE)

  year_candidates <- c(member_years[["year"]], archive_years[["year"]])
  reference_candidates <- c(
    reference_year, member_years[["rcom_reference_year"]], archive_years[["rcom_reference_year"]]
  )
  warn_fude_year_conflict("data_year", c(layer[["data_year"]], year_candidates), name)
  warn_fude_year_conflict("rcom_reference_year", c(layer[["rcom_reference_year"]], reference_candidates), name)
  layer$data_year <- fill_missing_fude_year(layer[["data_year"]], year_candidates, nrow(layer))
  layer$rcom_reference_year <- fill_missing_fude_year(layer[["rcom_reference_year"]], reference_candidates, nrow(layer))
  layer$local_government_cd <- fude_layer_lg_codes(layer)
  layer
}
