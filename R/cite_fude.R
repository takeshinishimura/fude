#' Generate citation text for Fude Polygon and related data
#'
#' @description
#' `cite_fude()` generates citation text in Japanese and English from Fude
#' Polygon data, agricultural community boundary data, land improvement project
#' polygon data, and statistics joined by [read_ikasudb()].
#'
#' @param data
#'   A data frame or a list, possibly nested, of data frames containing
#'   a known `issue_year` or `boundary_year`, land improvement project metadata,
#'   or statistics source metadata recorded by [read_ikasudb()]. Use a list to
#'   cite multiple objects together. Missing and blank years are ignored.
#'
#' @details
#' Statistics from [MAFF's local agriculture database](https://www.maff.go.jp/j/tokei/census/shuraku_data/)
#' are identified by their file name. The citation also includes the source
#' data year and agricultural community reference year when available.
#' Land improvement project polygons are identified by a `uuid` column in the
#' absence of `polygon_uuid`. A citation is included for each distinct
#' combination of project type, `data_year`, and `rcom_year` with at
#' least one known year or project type. For polygons read with [sf::read_sf()],
#' supply the original MAFF filename as the name of a list element to recover
#' years from the filename. The district code column identifies the project
#' type (`N_TIKU_CODE` for national projects or `P_TIKU_CODE` for prefectural
#' projects, regardless of case). If both columns are present, the code values
#' identify the project type for each polygon. The filename can also supply
#' the project type when it cannot be determined from the district codes.
#'
#' @returns
#'   A list of two character vectors, `ja` for Japanese citations and `en` for
#'   English citations. Each string gives one source and its publisher. The
#'   sources appear in the same order in both vectors.
#'
#' @examples
#' polygons <- data.frame(issue_year = 2026L)
#' boundaries <- data.frame(boundary_year = 2025L)
#' citations <- cite_fude(list(polygons, boundaries))
#' citations$ja
#' citations$en
#'
#' projects <- data.frame(
#'   uuid = "a", n_tiku_code = "07380003", data_year = 2024L, rcom_year = 2025L
#' )
#' cite_fude(projects)$en
#'
#' @export
cite_fude <- function(
  data
) {
  if (!is.data.frame(data) && !is.list(data)) {
    stop("`data` must be a data frame or a list.", call. = FALSE)
  }

  collect_frames <- function(x, source_name = NA_character_) {
    if (is.data.frame(x)) {
      return(stats::setNames(list(x), rep_len(as.character(source_name), 1L)))
    }
    if (is.list(x)) {
      frames <- lapply(seq_along(x), \(i) collect_frames(x[[i]], names(x)[i]))
      return(unlist(frames, recursive = FALSE))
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
  projects <- collect_land_improvement_sources(frames)
  sources <- unique(dplyr::bind_rows(lapply(frames, attr, which = "ikasudb_sources", exact = TRUE)))
  if (!length(issue_years) && !length(boundary_years) && !nrow(projects) && !nrow(sources)) {
    stop(
      "`data` must contain at least one known `issue_year` or `boundary_year`, ",
      "a known year or project type for land improvement project polygons, or statistics source metadata from `read_ikasudb()`.",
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

  if (nrow(projects)) {
    years <- format_citation_years(projects)
    type_ja <- unname(c(national = "\u56FD\u55B6", prefectural = "\u90FD\u9053\u5E9C\u770C\u55B6")[projects$project_type])
    has_type <- !is.na(projects$project_type)
    en_details <- paste0(
      ifelse(has_type, paste0(projects$project_type, " projects"), ""),
      ifelse(has_type & nzchar(years$en), ", ", ""),
      years$en
    )
    parts_ja <- c(parts_ja, paste0(
      "\u300C\u571F\u5730\u6539\u826F\u4E8B\u696D",
      ifelse(has_type, paste0("\uFF08", type_ja, "\uFF09"), ""),
      "\u30DD\u30EA\u30B4\u30F3\u30C7\u30FC\u30BF",
      ifelse(nzchar(years$ja), paste0("\uFF08", years$ja, "\uFF09"), ""), "\u300D"
    ))
    parts_en <- c(parts_en, paste0(
      '"Land Improvement Project Polygon Data',
      ifelse(nzchar(en_details), paste0(" (", en_details, ")"), ""), '"'
    ))
  }

  if (nrow(sources)) {
    statistics <- format_ikasudb_citations(sources)
    parts_ja <- c(parts_ja, statistics$ja)
    parts_en <- c(parts_en, statistics$en)
  }

  list(
    ja = paste0("\u8FB2\u6797\u6C34\u7523\u7701", parts_ja),
    en = paste0("Ministry of Agriculture, Forestry and Fisheries, ", parts_en)
  )
}

collect_land_improvement_sources <- function(frames) {
  frames <- Filter(is_land_improvement_layer, frames)
  projects <- lapply(seq_along(frames), function(i) {
    source_name <- names(frames)[i]
    frame <- normalize_project_metadata(frames[[i]], source_name)
    data.frame(
      project_type = land_improvement_project_type(frame, source_name),
      data_year = as.character(frame$data_year),
      rcom_year = as.character(frame$rcom_year)
    )
  })

  empty <- data.frame(project_type = character(), data_year = character(), rcom_year = character())
  dplyr::bind_rows(empty, projects) |>
    dplyr::filter(!is.na(.data$project_type) | !is.na(.data$data_year) | !is.na(.data$rcom_year)) |>
    dplyr::distinct() |>
    dplyr::arrange(.data$data_year, .data$rcom_year, .data$project_type)
}

format_ikasudb_citations <- function(
  sources
) {
  years <- format_citation_years(sources)
  list(
    ja = paste0(
      "\u300C\u5730\u57DF\u306E\u8FB2\u696D\u3092\u898B\u3066\u30FB\u77E5\u3063\u3066\u30FB\u6D3B\u304B\u3059DB\uFF08", sources$filename,
      ifelse(nzchar(years$ja), paste0("\u3001", years$ja), ""),
      "\uFF09\u300D"
    ),
    en = paste0(
      "\"Local Agriculture Database (Ikasu DB, ", sources$filename,
      ifelse(nzchar(years$en), paste0(", ", years$en), ""),
      ")\""
    )
  )
}

format_citation_years <- function(sources) {
  has_data_year <- !is.na(sources$data_year)
  has_reference_year <- !is.na(sources$rcom_year)
  both <- has_data_year & has_reference_year
  list(
    ja = paste0(
      ifelse(has_data_year, paste0("\u539F\u5178\u5E74\u6B21 ", sources$data_year, "\u5E74"), ""),
      ifelse(both, "\u3001", ""),
      ifelse(has_reference_year, paste0(sources$rcom_year, "\u5E74\u8FB2\u696D\u96C6\u843D\u57FA\u6E96"), "")
    ),
    en = paste0(
      ifelse(has_data_year, paste0("source data year ", sources$data_year), ""),
      ifelse(both, ", ", ""),
      ifelse(has_reference_year, paste0("agricultural community reference year ", sources$rcom_year), "")
    )
  )
}
