#' Generate citation text for Fude Polygon and related data
#'
#' @description
#' `cite_fude()` generates citation text in Japanese and English from Fude
#' Polygon data, agricultural community boundary data, and statistics joined by
#' [read_ikasudb()].
#'
#' @param data
#'   A data frame or a list, possibly nested, of data frames containing
#'   a known `issue_year` or `boundary_year`, or the statistics source
#'   metadata recorded by [read_ikasudb()]. Use a list to cite multiple objects
#'   together. Missing and blank years are ignored.
#'
#' @details
#' Statistics from [MAFF's local agriculture database](https://www.maff.go.jp/j/tokei/census/shuraku_data/)
#' are identified by their file name. The citation also includes the source
#' data year and agricultural community reference year when available.
#'
#' @returns
#'   A list with two elements: `ja` for Japanese citation text and `en` for
#'   English citation text.
#'
#' @examples
#' polygons <- data.frame(issue_year = 2026L)
#' boundaries <- data.frame(boundary_year = 2025L)
#' cite_fude(list(polygons, boundaries))$en
#'
#' @export
cite_fude <- function(
  data
) {
  if (!is.data.frame(data) && !is.list(data)) {
    stop("`data` must be a data frame or a list.", call. = FALSE)
  }

  collect_frames <- function(x) {
    if (is.data.frame(x)) {
      return(list(x))
    }
    if (is.list(x)) {
      return(unlist(lapply(x, collect_frames), recursive = FALSE, use.names = FALSE))
    }
    list()
  }

  frames <- collect_frames(data)
  collect_years <- function(column) {
    years <- unlist(lapply(frames, \(x) trimws(as.character(x[[column]]))), use.names = FALSE)
    sort(unique(years[!is.na(years) & nzchar(years)]))
  }

  issue_years <- collect_years("issue_year")
  boundary_years <- collect_years("boundary_year")
  sources <- unique(dplyr::bind_rows(lapply(frames, attr, which = "ikasudb_sources", exact = TRUE)))
  if (!length(issue_years) && !length(boundary_years) && !nrow(sources)) {
    stop(
      "`data` must contain at least one known `issue_year` or `boundary_year`, ",
      "or statistics source metadata from `read_ikasudb()`.",
      call. = FALSE
    )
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

  if (nrow(sources)) {
    statistics <- format_ikasudb_citations(sources)
    parts_ja <- c(parts_ja, statistics$ja)
    parts_en <- c(parts_en, statistics$en)
  }

  source_text_en <- if (length(parts_en) > 2L) {
    paste0(paste(utils::head(parts_en, -1L), collapse = ", "), ", and ", utils::tail(parts_en, 1L))
  } else {
    paste(parts_en, collapse = " and ")
  }

  list(
    ja = paste0(
      "\u8FB2\u6797\u6C34\u7523\u7701",
      paste(parts_ja, collapse = "\u304A\u3088\u3073"),
      "\u3092\u52A0\u5DE5\u3057\u3066\u4F5C\u6210\u3002"
    ),
    en = paste0(
      "Adapted from ", source_text_en,
      ", published by the Ministry of Agriculture, Forestry and Fisheries."
    )
  )
}

format_ikasudb_citations <- function(
  sources
) {
  has_data_year <- !is.na(sources$data_year)
  has_reference_year <- !is.na(sources$rcom_reference_year)
  list(
    ja = paste0(
      "\u300C\u5730\u57DF\u306E\u8FB2\u696D\u3092\u898B\u3066\u30FB\u77E5\u3063\u3066\u30FB\u6D3B\u304B\u3059DB\uFF08", sources$filename,
      ifelse(has_data_year, paste0("\u3001\u539F\u5178\u5E74\u6B21 ", sources$data_year, "\u5E74"), ""),
      ifelse(has_reference_year, paste0("\u3001", sources$rcom_reference_year, "\u5E74\u8FB2\u696D\u96C6\u843D\u57FA\u6E96"), ""),
      "\uFF09\u300D"
    ),
    en = paste0(
      "\"Local Agriculture Database (Ikasu DB, ", sources$filename,
      ifelse(has_data_year, paste0(", source data year ", sources$data_year), ""),
      ifelse(has_reference_year, paste0(", agricultural community reference year ", sources$rcom_reference_year), ""),
      ")\""
    )
  )
}
