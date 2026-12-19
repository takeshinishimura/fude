#' List the contents of Fude or land improvement project polygon data
#'
#' @description
#' `ls_fude()` summarizes the contents of a polygon data object returned by
#' [read_fude()]. It reports the data name, issue or data year, agricultural community
#' reference year (`rcom_reference_year`), local government code, prefecture and
#' municipality names, and number of records.
#'
#' @param data
#'   Fude or land improvement project polygon data returned by [read_fude()],
#'   or a data frame or list of data frames with a `polygon_uuid` or `uuid` column.
#'
#' @returns
#'   A data frame with one row per combination of data name, issue or data year,
#'   agricultural community reference year, and local government code. Fude
#'   Polygon counts are given in `n_parcels` by `issue_year`. Land improvement
#'   project polygon counts are given in `n_polygons` by `data_year`. Both sets
#'   of columns are included for mixed input. Missing years and local
#'   government codes are reported as `NA` using the recorded columns only.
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
      "name", "issue_year", "data_year", "rcom_reference_year", "local_government_cd"
    ))))

  return(x)
}

process_ls_fude <- function(
  data,
  name = NA_character_
) {
  project <- is_land_improvement_layer(data)
  year_column <- if (project) "data_year" else "issue_year"
  count_column <- if (project) "n_polygons" else "n_parcels"
  data <- sf::st_drop_geometry(data)
  n <- nrow(data)
  data$name <- rep(name, n)
  data[[year_column]] <- fill_missing_fude_year(data[[year_column]], NA_integer_, n)
  data$rcom_reference_year <- fill_missing_fude_year(data[["rcom_reference_year"]], NA_integer_, n)
  codes <- rep_len(fude_to_lg_code(data), n)
  data$local_government_cd <- dplyr::na_if(trimws(codes, whitespace = "[\\h\\v]"), "")

  data |>
    dplyr::count(
      .data$name,
      .data[[year_column]],
      .data$rcom_reference_year,
      .data$local_government_cd,
      name = count_column
    ) |>
    dplyr::mutate(
      pref_name = fude::pref_code_table$pref_name[
        match(
          substr(.data$local_government_cd, 1, 2),
          fude::pref_code_table$pref
        )
      ],
      city_name = get_lg_name(.data$local_government_cd, romaji = NULL),
      city_romaji = get_lg_name(.data$local_government_cd, romaji = "title")
    )
}
