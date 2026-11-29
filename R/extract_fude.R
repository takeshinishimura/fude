#' Extract a subset of Fude Polygon data
#'
#' @description
#' `extract_fude()` extracts a subset of Fude Polygon data returned by
#' [read_fude()] by year, municipality, former municipality, and/or
#' agricultural community.
#'
#' @param data
#'   A Fude Polygon data object returned by [read_fude()]. `data` may be a single
#'   data frame or a list of data frames.
#' @param year
#'   A numeric vector of issue years to extract. If `NULL`, all years are kept.
#' @param city
#'   A character vector of municipality names or local government codes used to
#'   identify target municipalities. If `NULL`, all municipalities are kept.
#' @param kcity
#'   A character vector of regular expression patterns used to match former
#'   municipality names in Japanese.
#' @param rcom
#'   A character vector of regular expression patterns used to match agricultural
#'   community names in Japanese.
#'
#' @details
#' The community key column name is matched case-insensitively and standardized
#' to `key`. Keys are stored as ten-character strings, with leading zeros
#' restored for numeric keys and blank values treated as missing. Community
#' names are looked up using each parcel's `rcom_year`, with 2020 used when that
#' year is missing. Multiple key columns in a layer or a nonblank key with an
#' invalid format cause an error.
#'
#' Parcels without a community key can only be filtered by municipality code.
#' A warning is issued if `kcity` or `rcom` is specified and the result includes
#' these parcels. Use [combine_fude()] with community boundaries for spatial
#' matching of parcels without keys.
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
  year = NULL,
  city = NULL,
  kcity = "",
  rcom = ""
) {
  validate_fude(data)

  layers <- if (is.data.frame(data)) list(data) else data
  x <- fude_by_issue_year(lapply(layers, normalize_extract_fude_keys), year)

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

  key <- x[["key"]]
  if (is.null(key)) {
    key <- rep(NA_character_, nrow(x))
  }
  keep <- rep(FALSE, nrow(x))

  for (basis_year in unique(reference_year)) {
    rows <- which(reference_year == basis_year)
    target_key <- find_key(
      city = city,
      kcity = kcity,
      rcom = rcom,
      rcom_year = basis_year
    )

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
      "Results include parcels without community keys that were filtered only by municipality. ",
      "Use `combine_fude()` with community boundaries to match these parcels spatially.",
      call. = FALSE
    )
  }

  x[keep, , drop = FALSE]
}

normalize_extract_fude_keys <- function(
  layer
) {
  key_col <- which(tolower(names(layer)) == "key")
  if (length(key_col) > 1L) {
    stop("Each layer in `data` can contain only one `key` column (case-insensitive).", call. = FALSE)
  }
  if (length(key_col) == 1L) {
    names(layer)[key_col] <- "key"
    layer <- normalize_fude_keys(layer, "`data`", allow_missing = TRUE)
  }
  layer
}
