#' Generate citation text for Fude Polygon data
#'
#' @description
#' `cite_fude()` generates citation text in Japanese and English from Fude
#' Polygon data and related boundary data.
#'
#' @param data
#'   A data frame or a list, possibly nested, of data frames containing
#'   `issue_year` or `boundary_data_year`. Use `list(polygons, boundaries)`
#'   to cite both datasets together. Missing and blank years are ignored.
#'   Supply at least one known year.
#'
#' @returns
#'   A list with two elements: `ja` for Japanese citation text and `en` for
#'   English citation text.
#'
#' @examples
#' polygons <- data.frame(issue_year = 2026L)
#' boundaries <- data.frame(boundary_data_year = 2025L)
#' cite_fude(list(polygons, boundaries))$en
#'
#' @export
cite_fude <- function(
  data
) {
  if (!is.data.frame(data) && !is.list(data)) {
    stop("`data` must be a data frame or a list.", call. = FALSE)
  }

  collect_years <- function(x, column) {
    if (is.data.frame(x)) {
      years <- trimws(as.character(x[[column]]))
      return(years[!is.na(years) & nzchar(years)])
    }
    if (is.list(x)) {
      return(unlist(lapply(x, collect_years, column = column), use.names = FALSE))
    }
    character()
  }

  issue_years <- sort(unique(collect_years(data, "issue_year")))
  boundary_years <- sort(unique(collect_years(data, "boundary_data_year")))
  if (!length(issue_years) && !length(boundary_years)) {
    stop("`data` must contain at least one known `issue_year` or `boundary_data_year`.", call. = FALSE)
  }

  parts_ja <- parts_en <- character()
  if (length(issue_years)) {
    parts_ja <- paste0(
      "\u300C\u7B46\u30DD\u30EA\u30B4\u30F3\u30C7\u30FC\u30BF\uFF08",
      paste(issue_years, collapse = "\uFF0C"),
      "\u5E74\u5EA6\u516C\u958B\uFF09\u300D"
    )
    parts_en <- paste0(
      "\"Fude Polygon Data (released in FY ", paste(issue_years, collapse = ", "), ")\""
    )
  }

  if (length(boundary_years)) {
    boundary_ja <- paste0(
      "\u300C\u8FB2\u696D\u96C6\u843D\u5883\u754C\u30C7\u30FC\u30BF\uFF08",
      paste(boundary_years, collapse = "\uFF0C"),
      "\u5E74\u5EA6\uFF09\u300D"
    )
    boundary_en <- paste0(
      "\"Agricultural Community Boundary Data (FY ", paste(boundary_years, collapse = ", "), ")\""
    )
    parts_ja <- c(parts_ja, boundary_ja)
    parts_en <- c(parts_en, boundary_en)
  }

  list(
    ja = paste0(
      "\u8FB2\u6797\u6C34\u7523\u7701",
      paste(parts_ja, collapse = "\u304A\u3088\u3073"),
      "\u3092\u52A0\u5DE5\u3057\u3066\u4F5C\u6210\u3002"
    ),
    en = paste0(
      "Adapted from ", paste(parts_en, collapse = " and "),
      ", published by the Ministry of Agriculture, Forestry and Fisheries."
    )
  )
}
