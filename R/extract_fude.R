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
#' @returns
#'   An [sf::sf()] object containing the extracted subset.
#'
#' @seealso [read_fude()]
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

  x <- fude_by_issue_year(data, year)

  has_location_filter <- any(
    nzchar(c(city, kcity, rcom), keepNA = TRUE),
    na.rm = TRUE
  )
  if (!has_location_filter || nrow(x) == 0L) {
    return(x)
  }

  reference_year <- rep("2020", nrow(x))
  if ("rcom_year" %in% names(x)) {
    known_year <- !is.na(x$rcom_year)
    reference_year[known_year] <- as.character(x$rcom_year[known_year])
  }

  has_key <- "key" %in% names(x)
  has_lg_code <- "local_government_cd" %in% names(x)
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

    if (has_key) {
      keep[rows] <- x$key[rows] %in% target_key
      rows <- rows[is.na(x$key[rows])]
    } else if (!has_lg_code) {
      keep[rows] <- TRUE
    }

    if (has_lg_code && length(rows) > 0L) {
      keep[rows] <- x$local_government_cd[rows] %in% modulus11(target_key)
    }
  }

  x[keep, , drop = FALSE]
}
