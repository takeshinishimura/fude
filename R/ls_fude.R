#' List the contents of Fude or land improvement project polygon data
#'
#' @description
#' `ls_fude()` summarizes the contents of a polygon data object returned by
#' [read_fude()]. It reports the data name, issue or data year, agricultural
#' community reference year (`rcom_year`), local government code, prefecture
#' and municipality names in Japanese and romaji, and number of records.
#'
#' @param data
#'   Fude or land improvement project polygon data returned by [read_fude()]
#'   or read with [sf::read_sf()]. Accepts a data frame or list of data frames
#'   with a `polygon_uuid` or `uuid` column.
#'
#' @returns
#'   A data frame with one row per combination of data name, issue or data year,
#'   agricultural community reference year, and local government code.
#'   `n_polygons` gives the number of records. Fude Polygon layers use
#'   `issue_year`, and land improvement project layers use `data_year`.
#'   Mixed input includes both year columns. The output places `pref_romaji`
#'   after `pref_name` and the year columns at the end. Missing years are
#'   reported as `NA`. Missing local government codes are derived from valid
#'   community keys when available.
#'
#' @seealso [read_fude()]
#'
#' @export
ls_fude <- function(
  data
) {
  validate_fude(data, allow_projects = TRUE)

  layers <- if (is.data.frame(data)) list(data) else data
  layer_names <- names(layers)
  if (is.null(layer_names)) {
    layer_names <- rep(NA_character_, length(layers))
  }

  x <- Map(process_ls_fude, layers, layer_names) |>
    dplyr::bind_rows() |>
    dplyr::arrange(dplyr::across(dplyr::any_of(c(
      "name", "issue_year", "data_year", "rcom_year", "local_government_cd"
    )))) |>
    dplyr::relocate(
      "name", "n_polygons", "local_government_cd",
      "pref_name", "pref_romaji", "city_name", "city_romaji",
      dplyr::any_of(c("issue_year", "data_year")), "rcom_year"
    )

  return(x)
}

process_ls_fude <- function(
  data,
  name = NA_character_
) {
  project <- is_land_improvement_layer(data)
  year_column <- if (project) "data_year" else "issue_year"
  data <- sf::st_drop_geometry(data)
  n <- nrow(data)
  data$name <- rep(name, n)
  data[[year_column]] <- fill_missing_fude_year(data[[year_column]], NA_integer_, n)
  data$rcom_year <- fill_missing_fude_year(data[["rcom_year"]], NA_integer_, n)
  data$local_government_cd <- dplyr::na_if(fude_layer_lg_codes(data), "")

  counts <- dplyr::count(
    data, .data$name, .data[[year_column]], .data$rcom_year,
    .data$local_government_cd, name = "n_polygons"
  )
  prefectures <- fude::pref_code_table
  pref_index <- match(substr(counts$local_government_cd, 1L, 2L), prefectures$pref)
  counts |>
    dplyr::mutate(
      pref_name = prefectures$pref_name[pref_index],
      pref_romaji = prefectures$pref_romaji[pref_index],
      city_name = get_lg_name(.data$local_government_cd, romaji = NULL),
      city_romaji = get_lg_name(.data$local_government_cd, romaji = "title")
    )
}
