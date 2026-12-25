#' Extract a subset of Fude or land improvement project polygon data
#'
#' @description
#' `extract_fude()` extracts a subset of Fude or land improvement project
#' polygon data returned by [read_fude()] by year, municipality, former
#' municipality, and/or agricultural community.
#'
#' @param data
#'   Fude or land improvement project polygon data returned by [read_fude()]
#'   or read directly with [sf::read_sf()].
#'   Supply one polygon type per call, as a single data frame or a list of data frames.
#' @param issue_year
#'   A numeric vector of Fude Polygon release years to extract. If `NULL`, all
#'   release years are kept.
#' @param city
#'   A character vector of municipality names or local government codes used to
#'   identify target municipalities. If `NULL`, all municipalities are kept.
#' @param kcity
#'   A character vector of regular expression patterns used to match former
#'   municipality names in Japanese.
#' @param rcom
#'   A character vector of regular expression patterns used to match agricultural
#'   community names in Japanese.
#' @param data_year
#'   A numeric vector of source data years to extract for land improvement
#'   project polygons. If `NULL`, all data years are kept.
#'
#' @details
#' The community key column name is matched case-insensitively and standardized
#' to `key`. Keys are stored as ten-character strings, with leading zeros
#' restored for numeric keys and blank values treated as missing. Community
#' names are looked up using each polygon's `rcom_year`. For land improvement
#' project polygons with no reference year, regional names in the data are
#' used when available. Other inputs with a missing year use the 2020 lookup.
#' Naming a list element with its original MAFF filename supplies the years
#' for filtering. Multiple key columns or invalid nonblank keys cause an error.
#'
#' Polygons without a community key can only be filtered by municipality code.
#' A warning is issued if `kcity` or `rcom` is specified and the result includes
#' these polygons. For Fude polygons without keys, use [combine_fude()] with
#' community boundaries for spatial matching.
#'
#' @returns
#'   A data frame containing the extracted subset, returned as an [sf::sf()]
#'   object for spatial input.
#'
#' @seealso [read_fude()], [combine_fude()]
#'
#' @export
extract_fude <- function(
  data,
  issue_year = NULL,
  city = NULL,
  kcity = "",
  rcom = "",
  data_year = NULL
) {
  validate_fude(data, allow_projects = TRUE)

  layers <- if (is.data.frame(data)) list(data) else data
  project_layers <- vapply(layers, is_land_improvement_layer, logical(1))
  if (any(project_layers) && !all(project_layers)) {
    stop("Supply either Fude Polygon layers or land improvement project layers in each call.", call. = FALSE)
  }
  project <- all(project_layers)
  layers <- lapply(layers, normalize_extract_fude_keys)
  if (project) {
    if (!is.null(issue_year)) {
      stop("Use `data_year` to filter land improvement project polygons.", call. = FALSE)
    }
    for (i in seq_along(layers)) {
      layer <- normalize_project_metadata(layers[[i]], names(layers)[i])
      layer$local_government_cd <- fude_layer_lg_codes(layer)
      layers[[i]] <- layer
    }
    x <- bind_fude_by_year(layers, "data_year", data_year)
  } else {
    if (!is.null(data_year)) {
      stop("Use `issue_year` to filter Fude polygons.", call. = FALSE)
    }
    x <- fude_by_issue_year(layers, issue_year)
  }

  has_kcity_or_rcom <- any(nzchar(c(kcity, rcom), keepNA = TRUE), na.rm = TRUE)
  has_location_filter <- has_kcity_or_rcom || any(nzchar(city, keepNA = TRUE), na.rm = TRUE)
  if (!has_location_filter || nrow(x) == 0L) {
    return(x)
  }

  reference_year <- rep("2020", nrow(x))
  if ("rcom_year" %in% names(x)) {
    known_year <- !is.na(x$rcom_year)
    reference_year[known_year] <- as.character(x$rcom_year[known_year])
  }
  name_indices <- match(c("city_name", "kcity_name", "rcom_name"), tolower(names(x)))
  if (project && !anyNA(name_indices)) {
    reference_year[is.na(x$rcom_year)] <- NA_character_
  }

  key <- x[["key"]]
  if (is.null(key)) {
    key <- rep(NA_character_, nrow(x))
  }
  keep <- rep(FALSE, nrow(x))

  for (basis_year in unique(reference_year)) {
    if (is.na(basis_year)) {
      rows <- which(is.na(reference_year))
      lookup <- data.frame(
        key = key[rows], local_government_cd = x$local_government_cd[rows],
        city_name = x[[name_indices[1L]]][rows], city_kana = NA_character_,
        city_romaji = get_lg_name(x$local_government_cd[rows], romaji = "title"),
        kcity_name = x[[name_indices[2L]]][rows], rcom_name = x[[name_indices[3L]]][rows]
      )
      target_key <- unique(stats::na.omit(filter_region_names(lookup, city, kcity, rcom)$key))
    } else {
      rows <- which(reference_year == basis_year)
      target_key <- find_key(city = city, kcity = kcity, rcom = rcom, rcom_year = basis_year)
    }

    if (length(target_key) == 0L) {
      next
    }

    keep[rows] <- key[rows] %in% target_key
    unkeyed <- rows[is.na(key[rows])]
    if (length(unkeyed)) {
      keep[unkeyed] <- x$local_government_cd[unkeyed] %in% modulus11(target_key)
    }
  }

  if (has_kcity_or_rcom && any(keep & is.na(key))) {
    warning(
      "Results include ", if (project) "polygons" else "parcels",
      " without community keys that were filtered only by municipality.",
      if (!project) " Use `combine_fude()` with community boundaries to match these parcels spatially.",
      call. = FALSE
    )
  }

  x[keep, , drop = FALSE]
}

normalize_extract_fude_keys <- function(
  layer
) {
  layer <- standardize_fude_key_column(layer)
  if ("key" %in% names(layer)) {
    layer <- normalize_fude_keys(layer, "`data`", allow_missing = TRUE)
  }
  layer
}
